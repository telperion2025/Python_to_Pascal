{ Written by src/contextgen_goldens.py with CPython 3.12.13; do not edit. }

const
  Goldens: array[0..443] of string = (
    'ok none end pass with|start;body 7;after|ok|start;body 7;after|ok',
    'ok none end pass stack|start;body 7;after;below None|ok|start;body' +
    ' 7;after;below None|ok',
    'ok none end pass decorator|start;call;after;second;start;call;afte' +
    'r|ok|start;call;after;second;start;call;after|ok',
    'ok none end ValueError with|start;body 7|ValueError(body)|start;bo' +
    'dy 7|ValueError(body)',
    'ok none end ValueError stack|start;body 7;below ValueError(body)|V' +
    'alueError(body)|start;body 7;below ValueError(body)|ValueError(bod' +
    'y)',
    'ok none end ValueError decorator|start;call|ValueError(body)|start' +
    ';call|ValueError(body)',
    'ok none end KeyError with|start;body 7|KeyError(body)|start;body 7' +
    '|KeyError(body)',
    'ok none end KeyError stack|start;body 7;below KeyError(body)|KeyEr' +
    'ror(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok none end KeyError decorator|start;call|KeyError(body)|start;cal' +
    'l|KeyError(body)',
    'ok none end RuntimeError with|start;body 7|RuntimeError(body)|star' +
    't;body 7|RuntimeError(body)',
    'ok none end RuntimeError stack|start;body 7;below RuntimeError(bod' +
    'y)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runtim' +
    'eError(body)',
    'ok none end RuntimeError decorator|start;call|RuntimeError(body)|s' +
    'tart;call|RuntimeError(body)',
    'ok none raise pass with|start;body 7;after|LookupError(after)|star' +
    't;body 7;after|LookupError(after)',
    'ok none raise pass stack|start;body 7;after;below LookupError(afte' +
    'r)|LookupError(after)|start;body 7;after;below LookupError(after)|' +
    'LookupError(after)',
    'ok none raise pass decorator|start;call;after|LookupError(after)|s' +
    'tart;call;after|LookupError(after)',
    'ok none raise ValueError with|start;body 7|ValueError(body)|start;' +
    'body 7|ValueError(body)',
    'ok none raise ValueError stack|start;body 7;below ValueError(body)' +
    '|ValueError(body)|start;body 7;below ValueError(body)|ValueError(b' +
    'ody)',
    'ok none raise ValueError decorator|start;call|ValueError(body)|sta' +
    'rt;call|ValueError(body)',
    'ok none raise KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok none raise KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok none raise KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok none raise RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok none raise RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok none raise RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok none yield pass with|start;body 7;after|RuntimeError(generator ' +
    'didn''t stop)|start;body 7;after|RuntimeError(generator didn''t st' +
    'op)',
    'ok none yield pass stack|start;body 7;after;below RuntimeError(gen' +
    'erator didn''t stop)|RuntimeError(generator didn''t stop)|start;bo' +
    'dy 7;after;below RuntimeError(generator didn''t stop)|RuntimeError' +
    '(generator didn''t stop)',
    'ok none yield pass decorator|start;call;after|RuntimeError(generat' +
    'or didn''t stop)|start;call;after|RuntimeError(generator didn''t s' +
    'top)',
    'ok none yield ValueError with|start;body 7|ValueError(body)|start;' +
    'body 7|ValueError(body)',
    'ok none yield ValueError stack|start;body 7;below ValueError(body)' +
    '|ValueError(body)|start;body 7;below ValueError(body)|ValueError(b' +
    'ody)',
    'ok none yield ValueError decorator|start;call|ValueError(body)|sta' +
    'rt;call|ValueError(body)',
    'ok none yield KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok none yield KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok none yield KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok none yield RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok none yield RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok none yield RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok none dirty pass with|start;body 7;after|TypeError(cleanup)|star' +
    't;body 7;after|TypeError(cleanup)',
    'ok none dirty pass stack|start;body 7;after;below TypeError(cleanu' +
    'p)|TypeError(cleanup)|start;body 7;after;below TypeError(cleanup)|' +
    'TypeError(cleanup)',
    'ok none dirty pass decorator|start;call;after|TypeError(cleanup)|s' +
    'tart;call;after|TypeError(cleanup)',
    'ok none dirty ValueError with|start;body 7|ValueError(body)|start;' +
    'body 7|ValueError(body)',
    'ok none dirty ValueError stack|start;body 7;below ValueError(body)' +
    '|ValueError(body)|start;body 7;below ValueError(body)|ValueError(b' +
    'ody)',
    'ok none dirty ValueError decorator|start;call|ValueError(body)|sta' +
    'rt;call|ValueError(body)',
    'ok none dirty KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok none dirty KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok none dirty KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok none dirty RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok none dirty RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok none dirty RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok none stubborn pass with|start;body 7;after;closed by GeneratorE' +
    'xit|RuntimeError(generator ignored GeneratorExit)|start;body 7;aft' +
    'er;closed by GeneratorExit|RuntimeError(async generator ignored Ge' +
    'neratorExit)',
    'ok none stubborn pass stack|start;body 7;after;closed by Generator' +
    'Exit;below RuntimeError(generator ignored GeneratorExit)|RuntimeEr' +
    'ror(generator ignored GeneratorExit)|start;body 7;after;closed by ' +
    'GeneratorExit;below RuntimeError(async generator ignored Generator' +
    'Exit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok none stubborn pass decorator|start;call;after;closed by Generat' +
    'orExit|RuntimeError(generator ignored GeneratorExit)|start;call;af' +
    'ter;closed by GeneratorExit|RuntimeError(async generator ignored G' +
    'eneratorExit)',
    'ok none stubborn ValueError with|start;body 7|ValueError(body)|sta' +
    'rt;body 7|ValueError(body)',
    'ok none stubborn ValueError stack|start;body 7;below ValueError(bo' +
    'dy)|ValueError(body)|start;body 7;below ValueError(body)|ValueErro' +
    'r(body)',
    'ok none stubborn ValueError decorator|start;call|ValueError(body)|' +
    'start;call|ValueError(body)',
    'ok none stubborn KeyError with|start;body 7|KeyError(body)|start;b' +
    'ody 7|KeyError(body)',
    'ok none stubborn KeyError stack|start;body 7;below KeyError(body)|' +
    'KeyError(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok none stubborn KeyError decorator|start;call|KeyError(body)|star' +
    't;call|KeyError(body)',
    'ok none stubborn RuntimeError with|start;body 7|RuntimeError(body)' +
    '|start;body 7|RuntimeError(body)',
    'ok none stubborn RuntimeError stack|start;body 7;below RuntimeErro' +
    'r(body)|RuntimeError(body)|start;body 7;below RuntimeError(body)|R' +
    'untimeError(body)',
    'ok none stubborn RuntimeError decorator|start;call|RuntimeError(bo' +
    'dy)|start;call|RuntimeError(body)',
    'ok finally end pass with|start;body 7;finally;after|ok|start;body ' +
    '7;finally;after|ok',
    'ok finally end pass stack|start;body 7;finally;after;below None|ok' +
    '|start;body 7;finally;after;below None|ok',
    'ok finally end pass decorator|start;call;finally;after;second;star' +
    't;call;finally;after|ok|start;call;finally;after;second;start;call' +
    ';finally;after|ok',
    'ok finally end ValueError with|start;body 7;finally|ValueError(bod' +
    'y)|start;body 7;finally|ValueError(body)',
    'ok finally end ValueError stack|start;body 7;finally;below ValueEr' +
    'ror(body)|ValueError(body)|start;body 7;finally;below ValueError(b' +
    'ody)|ValueError(body)',
    'ok finally end ValueError decorator|start;call;finally|ValueError(' +
    'body)|start;call;finally|ValueError(body)',
    'ok finally end KeyError with|start;body 7;finally|KeyError(body)|s' +
    'tart;body 7;finally|KeyError(body)',
    'ok finally end KeyError stack|start;body 7;finally;below KeyError(' +
    'body)|KeyError(body)|start;body 7;finally;below KeyError(body)|Key' +
    'Error(body)',
    'ok finally end KeyError decorator|start;call;finally|KeyError(body' +
    ')|start;call;finally|KeyError(body)',
    'ok finally end RuntimeError with|start;body 7;finally|RuntimeError' +
    '(body)|start;body 7;finally|RuntimeError(body)',
    'ok finally end RuntimeError stack|start;body 7;finally;below Runti' +
    'meError(body)|RuntimeError(body)|start;body 7;finally;below Runtim' +
    'eError(body)|RuntimeError(body)',
    'ok finally end RuntimeError decorator|start;call;finally|RuntimeEr' +
    'ror(body)|start;call;finally|RuntimeError(body)',
    'ok finally raise pass with|start;body 7;finally;after|LookupError(' +
    'after)|start;body 7;finally;after|LookupError(after)',
    'ok finally raise pass stack|start;body 7;finally;after;below Looku' +
    'pError(after)|LookupError(after)|start;body 7;finally;after;below ' +
    'LookupError(after)|LookupError(after)',
    'ok finally raise pass decorator|start;call;finally;after|LookupErr' +
    'or(after)|start;call;finally;after|LookupError(after)',
    'ok finally raise ValueError with|start;body 7;finally|ValueError(b' +
    'ody)|start;body 7;finally|ValueError(body)',
    'ok finally raise ValueError stack|start;body 7;finally;below Value' +
    'Error(body)|ValueError(body)|start;body 7;finally;below ValueError' +
    '(body)|ValueError(body)',
    'ok finally raise ValueError decorator|start;call;finally|ValueErro' +
    'r(body)|start;call;finally|ValueError(body)',
    'ok finally raise KeyError with|start;body 7;finally|KeyError(body)' +
    '|start;body 7;finally|KeyError(body)',
    'ok finally raise KeyError stack|start;body 7;finally;below KeyErro' +
    'r(body)|KeyError(body)|start;body 7;finally;below KeyError(body)|K' +
    'eyError(body)',
    'ok finally raise KeyError decorator|start;call;finally|KeyError(bo' +
    'dy)|start;call;finally|KeyError(body)',
    'ok finally raise RuntimeError with|start;body 7;finally|RuntimeErr' +
    'or(body)|start;body 7;finally|RuntimeError(body)',
    'ok finally raise RuntimeError stack|start;body 7;finally;below Run' +
    'timeError(body)|RuntimeError(body)|start;body 7;finally;below Runt' +
    'imeError(body)|RuntimeError(body)',
    'ok finally raise RuntimeError decorator|start;call;finally|Runtime' +
    'Error(body)|start;call;finally|RuntimeError(body)',
    'ok finally yield pass with|start;body 7;finally;after|RuntimeError' +
    '(generator didn''t stop)|start;body 7;finally;after|RuntimeError(g' +
    'enerator didn''t stop)',
    'ok finally yield pass stack|start;body 7;finally;after;below Runti' +
    'meError(generator didn''t stop)|RuntimeError(generator didn''t sto' +
    'p)|start;body 7;finally;after;below RuntimeError(generator didn''t' +
    ' stop)|RuntimeError(generator didn''t stop)',
    'ok finally yield pass decorator|start;call;finally;after|RuntimeEr' +
    'ror(generator didn''t stop)|start;call;finally;after|RuntimeError(' +
    'generator didn''t stop)',
    'ok finally yield ValueError with|start;body 7;finally|ValueError(b' +
    'ody)|start;body 7;finally|ValueError(body)',
    'ok finally yield ValueError stack|start;body 7;finally;below Value' +
    'Error(body)|ValueError(body)|start;body 7;finally;below ValueError' +
    '(body)|ValueError(body)',
    'ok finally yield ValueError decorator|start;call;finally|ValueErro' +
    'r(body)|start;call;finally|ValueError(body)',
    'ok finally yield KeyError with|start;body 7;finally|KeyError(body)' +
    '|start;body 7;finally|KeyError(body)',
    'ok finally yield KeyError stack|start;body 7;finally;below KeyErro' +
    'r(body)|KeyError(body)|start;body 7;finally;below KeyError(body)|K' +
    'eyError(body)',
    'ok finally yield KeyError decorator|start;call;finally|KeyError(bo' +
    'dy)|start;call;finally|KeyError(body)',
    'ok finally yield RuntimeError with|start;body 7;finally|RuntimeErr' +
    'or(body)|start;body 7;finally|RuntimeError(body)',
    'ok finally yield RuntimeError stack|start;body 7;finally;below Run' +
    'timeError(body)|RuntimeError(body)|start;body 7;finally;below Runt' +
    'imeError(body)|RuntimeError(body)',
    'ok finally yield RuntimeError decorator|start;call;finally|Runtime' +
    'Error(body)|start;call;finally|RuntimeError(body)',
    'ok finally dirty pass with|start;body 7;finally;after|TypeError(cl' +
    'eanup)|start;body 7;finally;after|TypeError(cleanup)',
    'ok finally dirty pass stack|start;body 7;finally;after;below TypeE' +
    'rror(cleanup)|TypeError(cleanup)|start;body 7;finally;after;below ' +
    'TypeError(cleanup)|TypeError(cleanup)',
    'ok finally dirty pass decorator|start;call;finally;after|TypeError' +
    '(cleanup)|start;call;finally;after|TypeError(cleanup)',
    'ok finally dirty ValueError with|start;body 7;finally|ValueError(b' +
    'ody)|start;body 7;finally|ValueError(body)',
    'ok finally dirty ValueError stack|start;body 7;finally;below Value' +
    'Error(body)|ValueError(body)|start;body 7;finally;below ValueError' +
    '(body)|ValueError(body)',
    'ok finally dirty ValueError decorator|start;call;finally|ValueErro' +
    'r(body)|start;call;finally|ValueError(body)',
    'ok finally dirty KeyError with|start;body 7;finally|KeyError(body)' +
    '|start;body 7;finally|KeyError(body)',
    'ok finally dirty KeyError stack|start;body 7;finally;below KeyErro' +
    'r(body)|KeyError(body)|start;body 7;finally;below KeyError(body)|K' +
    'eyError(body)',
    'ok finally dirty KeyError decorator|start;call;finally|KeyError(bo' +
    'dy)|start;call;finally|KeyError(body)',
    'ok finally dirty RuntimeError with|start;body 7;finally|RuntimeErr' +
    'or(body)|start;body 7;finally|RuntimeError(body)',
    'ok finally dirty RuntimeError stack|start;body 7;finally;below Run' +
    'timeError(body)|RuntimeError(body)|start;body 7;finally;below Runt' +
    'imeError(body)|RuntimeError(body)',
    'ok finally dirty RuntimeError decorator|start;call;finally|Runtime' +
    'Error(body)|start;call;finally|RuntimeError(body)',
    'ok finally stubborn pass with|start;body 7;finally;after;closed by' +
    ' GeneratorExit|RuntimeError(generator ignored GeneratorExit)|start' +
    ';body 7;finally;after;closed by GeneratorExit|RuntimeError(async g' +
    'enerator ignored GeneratorExit)',
    'ok finally stubborn pass stack|start;body 7;finally;after;closed b' +
    'y GeneratorExit;below RuntimeError(generator ignored GeneratorExit' +
    ')|RuntimeError(generator ignored GeneratorExit)|start;body 7;final' +
    'ly;after;closed by GeneratorExit;below RuntimeError(async generato' +
    'r ignored GeneratorExit)|RuntimeError(async generator ignored Gene' +
    'ratorExit)',
    'ok finally stubborn pass decorator|start;call;finally;after;closed' +
    ' by GeneratorExit|RuntimeError(generator ignored GeneratorExit)|st' +
    'art;call;finally;after;closed by GeneratorExit|RuntimeError(async ' +
    'generator ignored GeneratorExit)',
    'ok finally stubborn ValueError with|start;body 7;finally|ValueErro' +
    'r(body)|start;body 7;finally|ValueError(body)',
    'ok finally stubborn ValueError stack|start;body 7;finally;below Va' +
    'lueError(body)|ValueError(body)|start;body 7;finally;below ValueEr' +
    'ror(body)|ValueError(body)',
    'ok finally stubborn ValueError decorator|start;call;finally|ValueE' +
    'rror(body)|start;call;finally|ValueError(body)',
    'ok finally stubborn KeyError with|start;body 7;finally|KeyError(bo' +
    'dy)|start;body 7;finally|KeyError(body)',
    'ok finally stubborn KeyError stack|start;body 7;finally;below KeyE' +
    'rror(body)|KeyError(body)|start;body 7;finally;below KeyError(body' +
    ')|KeyError(body)',
    'ok finally stubborn KeyError decorator|start;call;finally|KeyError' +
    '(body)|start;call;finally|KeyError(body)',
    'ok finally stubborn RuntimeError with|start;body 7;finally|Runtime' +
    'Error(body)|start;body 7;finally|RuntimeError(body)',
    'ok finally stubborn RuntimeError stack|start;body 7;finally;below ' +
    'RuntimeError(body)|RuntimeError(body)|start;body 7;finally;below R' +
    'untimeError(body)|RuntimeError(body)',
    'ok finally stubborn RuntimeError decorator|start;call;finally|Runt' +
    'imeError(body)|start;call;finally|RuntimeError(body)',
    'ok swallow end pass with|start;body 7;after|ok|start;body 7;after|' +
    'ok',
    'ok swallow end pass stack|start;body 7;after;below None|ok|start;b' +
    'ody 7;after;below None|ok',
    'ok swallow end pass decorator|start;call;after;second;start;call;a' +
    'fter|ok|start;call;after;second;start;call;after|ok',
    'ok swallow end ValueError with|start;body 7;caught ValueError(body' +
    ');after|ok|start;body 7;caught ValueError(body);after|ok',
    'ok swallow end ValueError stack|start;body 7;caught ValueError(bod' +
    'y);after;below None|ok|start;body 7;caught ValueError(body);after;' +
    'below None|ok',
    'ok swallow end ValueError decorator|start;call;caught ValueError(b' +
    'ody);after;second;start;call;caught ValueError(body);after|ok|star' +
    't;call;caught ValueError(body);after;second;start;call;caught Valu' +
    'eError(body);after|ok',
    'ok swallow end KeyError with|start;body 7;caught KeyError(body);af' +
    'ter|ok|start;body 7;caught KeyError(body);after|ok',
    'ok swallow end KeyError stack|start;body 7;caught KeyError(body);a' +
    'fter;below None|ok|start;body 7;caught KeyError(body);after;below ' +
    'None|ok',
    'ok swallow end KeyError decorator|start;call;caught KeyError(body)' +
    ';after;second;start;call;caught KeyError(body);after|ok|start;call' +
    ';caught KeyError(body);after;second;start;call;caught KeyError(bod' +
    'y);after|ok',
    'ok swallow end RuntimeError with|start;body 7;caught RuntimeError(' +
    'body);after|ok|start;body 7;caught RuntimeError(body);after|ok',
    'ok swallow end RuntimeError stack|start;body 7;caught RuntimeError' +
    '(body);after;below None|ok|start;body 7;caught RuntimeError(body);' +
    'after;below None|ok',
    'ok swallow end RuntimeError decorator|start;call;caught RuntimeErr' +
    'or(body);after;second;start;call;caught RuntimeError(body);after|o' +
    'k|start;call;caught RuntimeError(body);after;second;start;call;cau' +
    'ght RuntimeError(body);after|ok',
    'ok swallow raise pass with|start;body 7;after|LookupError(after)|s' +
    'tart;body 7;after|LookupError(after)',
    'ok swallow raise pass stack|start;body 7;after;below LookupError(a' +
    'fter)|LookupError(after)|start;body 7;after;below LookupError(afte' +
    'r)|LookupError(after)',
    'ok swallow raise pass decorator|start;call;after|LookupError(after' +
    ')|start;call;after|LookupError(after)',
    'ok swallow raise ValueError with|start;body 7;caught ValueError(bo' +
    'dy);after|LookupError(after)|start;body 7;caught ValueError(body);' +
    'after|LookupError(after)',
    'ok swallow raise ValueError stack|start;body 7;caught ValueError(b' +
    'ody);after;below LookupError(after)|LookupError(after)|start;body ' +
    '7;caught ValueError(body);after;below LookupError(after)|LookupErr' +
    'or(after)',
    'ok swallow raise ValueError decorator|start;call;caught ValueError' +
    '(body);after|LookupError(after)|start;call;caught ValueError(body)' +
    ';after|LookupError(after)',
    'ok swallow raise KeyError with|start;body 7;caught KeyError(body);' +
    'after|LookupError(after)|start;body 7;caught KeyError(body);after|' +
    'LookupError(after)',
    'ok swallow raise KeyError stack|start;body 7;caught KeyError(body)' +
    ';after;below LookupError(after)|LookupError(after)|start;body 7;ca' +
    'ught KeyError(body);after;below LookupError(after)|LookupError(aft' +
    'er)',
    'ok swallow raise KeyError decorator|start;call;caught KeyError(bod' +
    'y);after|LookupError(after)|start;call;caught KeyError(body);after' +
    '|LookupError(after)',
    'ok swallow raise RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body);after|LookupError(after)|start;body 7;caught RuntimeError(' +
    'body);after|LookupError(after)',
    'ok swallow raise RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);after;below LookupError(after)|LookupError(after)|start;b' +
    'ody 7;caught RuntimeError(body);after;below LookupError(after)|Loo' +
    'kupError(after)',
    'ok swallow raise RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body);after|LookupError(after)|start;call;caught RuntimeError' +
    '(body);after|LookupError(after)',
    'ok swallow yield pass with|start;body 7;after|RuntimeError(generat' +
    'or didn''t stop)|start;body 7;after|RuntimeError(generator didn''t' +
    ' stop)',
    'ok swallow yield pass stack|start;body 7;after;below RuntimeError(' +
    'generator didn''t stop)|RuntimeError(generator didn''t stop)|start' +
    ';body 7;after;below RuntimeError(generator didn''t stop)|RuntimeEr' +
    'ror(generator didn''t stop)',
    'ok swallow yield pass decorator|start;call;after|RuntimeError(gene' +
    'rator didn''t stop)|start;call;after|RuntimeError(generator didn''' +
    't stop)',
    'ok swallow yield ValueError with|start;body 7;caught ValueError(bo' +
    'dy);after|RuntimeError(generator didn''t stop after throw())|start' +
    ';body 7;caught ValueError(body);after|RuntimeError(generator didn''' +
    't stop after athrow())',
    'ok swallow yield ValueError stack|start;body 7;caught ValueError(b' +
    'ody);after;below RuntimeError(generator didn''t stop after throw()' +
    ')|RuntimeError(generator didn''t stop after throw())|start;body 7;' +
    'caught ValueError(body);after;below RuntimeError(generator didn''t' +
    ' stop after athrow())|RuntimeError(generator didn''t stop after at' +
    'hrow())',
    'ok swallow yield ValueError decorator|start;call;caught ValueError' +
    '(body);after|RuntimeError(generator didn''t stop after throw())|st' +
    'art;call;caught ValueError(body);after|RuntimeError(generator didn' +
    '''t stop after athrow())',
    'ok swallow yield KeyError with|start;body 7;caught KeyError(body);' +
    'after|RuntimeError(generator didn''t stop after throw())|start;bod' +
    'y 7;caught KeyError(body);after|RuntimeError(generator didn''t sto' +
    'p after athrow())',
    'ok swallow yield KeyError stack|start;body 7;caught KeyError(body)' +
    ';after;below RuntimeError(generator didn''t stop after throw())|Ru' +
    'ntimeError(generator didn''t stop after throw())|start;body 7;caug' +
    'ht KeyError(body);after;below RuntimeError(generator didn''t stop ' +
    'after athrow())|RuntimeError(generator didn''t stop after athrow()' +
    ')',
    'ok swallow yield KeyError decorator|start;call;caught KeyError(bod' +
    'y);after|RuntimeError(generator didn''t stop after throw())|start;' +
    'call;caught KeyError(body);after|RuntimeError(generator didn''t st' +
    'op after athrow())',
    'ok swallow yield RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body);after|RuntimeError(generator didn''t stop after throw())|s' +
    'tart;body 7;caught RuntimeError(body);after|RuntimeError(generator' +
    ' didn''t stop after athrow())',
    'ok swallow yield RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);after;below RuntimeError(generator didn''t stop after thr' +
    'ow())|RuntimeError(generator didn''t stop after throw())|start;bod' +
    'y 7;caught RuntimeError(body);after;below RuntimeError(generator d' +
    'idn''t stop after athrow())|RuntimeError(generator didn''t stop af' +
    'ter athrow())',
    'ok swallow yield RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body);after|RuntimeError(generator didn''t stop after throw()' +
    ')|start;call;caught RuntimeError(body);after|RuntimeError(generato' +
    'r didn''t stop after athrow())',
    'ok swallow dirty pass with|start;body 7;after|TypeError(cleanup)|s' +
    'tart;body 7;after|TypeError(cleanup)',
    'ok swallow dirty pass stack|start;body 7;after;below TypeError(cle' +
    'anup)|TypeError(cleanup)|start;body 7;after;below TypeError(cleanu' +
    'p)|TypeError(cleanup)',
    'ok swallow dirty pass decorator|start;call;after|TypeError(cleanup' +
    ')|start;call;after|TypeError(cleanup)',
    'ok swallow dirty ValueError with|start;body 7;caught ValueError(bo' +
    'dy);after|TypeError(cleanup)|start;body 7;caught ValueError(body);' +
    'after|TypeError(cleanup)',
    'ok swallow dirty ValueError stack|start;body 7;caught ValueError(b' +
    'ody);after;below TypeError(cleanup)|TypeError(cleanup)|start;body ' +
    '7;caught ValueError(body);after;below TypeError(cleanup)|TypeError' +
    '(cleanup)',
    'ok swallow dirty ValueError decorator|start;call;caught ValueError' +
    '(body);after|TypeError(cleanup)|start;call;caught ValueError(body)' +
    ';after|TypeError(cleanup)',
    'ok swallow dirty KeyError with|start;body 7;caught KeyError(body);' +
    'after|TypeError(cleanup)|start;body 7;caught KeyError(body);after|' +
    'TypeError(cleanup)',
    'ok swallow dirty KeyError stack|start;body 7;caught KeyError(body)' +
    ';after;below TypeError(cleanup)|TypeError(cleanup)|start;body 7;ca' +
    'ught KeyError(body);after;below TypeError(cleanup)|TypeError(clean' +
    'up)',
    'ok swallow dirty KeyError decorator|start;call;caught KeyError(bod' +
    'y);after|TypeError(cleanup)|start;call;caught KeyError(body);after' +
    '|TypeError(cleanup)',
    'ok swallow dirty RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body);after|TypeError(cleanup)|start;body 7;caught RuntimeError(' +
    'body);after|TypeError(cleanup)',
    'ok swallow dirty RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);after;below TypeError(cleanup)|TypeError(cleanup)|start;b' +
    'ody 7;caught RuntimeError(body);after;below TypeError(cleanup)|Typ' +
    'eError(cleanup)',
    'ok swallow dirty RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body);after|TypeError(cleanup)|start;call;caught RuntimeError' +
    '(body);after|TypeError(cleanup)',
    'ok swallow stubborn pass with|start;body 7;after;closed by Generat' +
    'orExit|RuntimeError(generator ignored GeneratorExit)|start;body 7;' +
    'after;closed by GeneratorExit|RuntimeError(async generator ignored' +
    ' GeneratorExit)',
    'ok swallow stubborn pass stack|start;body 7;after;closed by Genera' +
    'torExit;below RuntimeError(generator ignored GeneratorExit)|Runtim' +
    'eError(generator ignored GeneratorExit)|start;body 7;after;closed ' +
    'by GeneratorExit;below RuntimeError(async generator ignored Genera' +
    'torExit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok swallow stubborn pass decorator|start;call;after;closed by Gene' +
    'ratorExit|RuntimeError(generator ignored GeneratorExit)|start;call' +
    ';after;closed by GeneratorExit|RuntimeError(async generator ignore' +
    'd GeneratorExit)',
    'ok swallow stubborn ValueError with|start;body 7;caught ValueError' +
    '(body);after;closed by GeneratorExit|RuntimeError(generator ignore' +
    'd GeneratorExit)|start;body 7;caught ValueError(body);after;closed' +
    ' by GeneratorExit|RuntimeError(async generator ignored GeneratorEx' +
    'it)',
    'ok swallow stubborn ValueError stack|start;body 7;caught ValueErro' +
    'r(body);after;closed by GeneratorExit;below RuntimeError(generator' +
    ' ignored GeneratorExit)|RuntimeError(generator ignored GeneratorEx' +
    'it)|start;body 7;caught ValueError(body);after;closed by Generator' +
    'Exit;below RuntimeError(async generator ignored GeneratorExit)|Run' +
    'timeError(async generator ignored GeneratorExit)',
    'ok swallow stubborn ValueError decorator|start;call;caught ValueEr' +
    'ror(body);after;closed by GeneratorExit|RuntimeError(generator ign' +
    'ored GeneratorExit)|start;call;caught ValueError(body);after;close' +
    'd by GeneratorExit|RuntimeError(async generator ignored GeneratorE' +
    'xit)',
    'ok swallow stubborn KeyError with|start;body 7;caught KeyError(bod' +
    'y);after;closed by GeneratorExit|RuntimeError(generator ignored Ge' +
    'neratorExit)|start;body 7;caught KeyError(body);after;closed by Ge' +
    'neratorExit|RuntimeError(async generator ignored GeneratorExit)',
    'ok swallow stubborn KeyError stack|start;body 7;caught KeyError(bo' +
    'dy);after;closed by GeneratorExit;below RuntimeError(generator ign' +
    'ored GeneratorExit)|RuntimeError(generator ignored GeneratorExit)|' +
    'start;body 7;caught KeyError(body);after;closed by GeneratorExit;b' +
    'elow RuntimeError(async generator ignored GeneratorExit)|RuntimeEr' +
    'ror(async generator ignored GeneratorExit)',
    'ok swallow stubborn KeyError decorator|start;call;caught KeyError(' +
    'body);after;closed by GeneratorExit|RuntimeError(generator ignored' +
    ' GeneratorExit)|start;call;caught KeyError(body);after;closed by G' +
    'eneratorExit|RuntimeError(async generator ignored GeneratorExit)',
    'ok swallow stubborn RuntimeError with|start;body 7;caught RuntimeE' +
    'rror(body);after;closed by GeneratorExit|RuntimeError(generator ig' +
    'nored GeneratorExit)|start;body 7;caught RuntimeError(body);after;' +
    'closed by GeneratorExit|RuntimeError(async generator ignored Gener' +
    'atorExit)',
    'ok swallow stubborn RuntimeError stack|start;body 7;caught Runtime' +
    'Error(body);after;closed by GeneratorExit;below RuntimeError(gener' +
    'ator ignored GeneratorExit)|RuntimeError(generator ignored Generat' +
    'orExit)|start;body 7;caught RuntimeError(body);after;closed by Gen' +
    'eratorExit;below RuntimeError(async generator ignored GeneratorExi' +
    't)|RuntimeError(async generator ignored GeneratorExit)',
    'ok swallow stubborn RuntimeError decorator|start;call;caught Runti' +
    'meError(body);after;closed by GeneratorExit|RuntimeError(generator' +
    ' ignored GeneratorExit)|start;call;caught RuntimeError(body);after' +
    ';closed by GeneratorExit|RuntimeError(async generator ignored Gene' +
    'ratorExit)',
    'ok reraise end pass with|start;body 7;after|ok|start;body 7;after|' +
    'ok',
    'ok reraise end pass stack|start;body 7;after;below None|ok|start;b' +
    'ody 7;after;below None|ok',
    'ok reraise end pass decorator|start;call;after;second;start;call;a' +
    'fter|ok|start;call;after;second;start;call;after|ok',
    'ok reraise end ValueError with|start;body 7;caught ValueError(body' +
    ')|ValueError(body)|start;body 7;caught ValueError(body)|ValueError' +
    '(body)',
    'ok reraise end ValueError stack|start;body 7;caught ValueError(bod' +
    'y);below ValueError(body)|ValueError(body)|start;body 7;caught Val' +
    'ueError(body);below ValueError(body)|ValueError(body)',
    'ok reraise end ValueError decorator|start;call;caught ValueError(b' +
    'ody)|ValueError(body)|start;call;caught ValueError(body)|ValueErro' +
    'r(body)',
    'ok reraise end KeyError with|start;body 7;caught KeyError(body)|Ke' +
    'yError(body)|start;body 7;caught KeyError(body)|KeyError(body)',
    'ok reraise end KeyError stack|start;body 7;caught KeyError(body);b' +
    'elow KeyError(body)|KeyError(body)|start;body 7;caught KeyError(bo' +
    'dy);below KeyError(body)|KeyError(body)',
    'ok reraise end KeyError decorator|start;call;caught KeyError(body)' +
    '|KeyError(body)|start;call;caught KeyError(body)|KeyError(body)',
    'ok reraise end RuntimeError with|start;body 7;caught RuntimeError(' +
    'body)|RuntimeError(body)|start;body 7;caught RuntimeError(body)|Ru' +
    'ntimeError(body)',
    'ok reraise end RuntimeError stack|start;body 7;caught RuntimeError' +
    '(body);below RuntimeError(body)|RuntimeError(body)|start;body 7;ca' +
    'ught RuntimeError(body);below RuntimeError(body)|RuntimeError(body' +
    ')',
    'ok reraise end RuntimeError decorator|start;call;caught RuntimeErr' +
    'or(body)|RuntimeError(body)|start;call;caught RuntimeError(body)|R' +
    'untimeError(body)',
    'ok reraise raise pass with|start;body 7;after|LookupError(after)|s' +
    'tart;body 7;after|LookupError(after)',
    'ok reraise raise pass stack|start;body 7;after;below LookupError(a' +
    'fter)|LookupError(after)|start;body 7;after;below LookupError(afte' +
    'r)|LookupError(after)',
    'ok reraise raise pass decorator|start;call;after|LookupError(after' +
    ')|start;call;after|LookupError(after)',
    'ok reraise raise ValueError with|start;body 7;caught ValueError(bo' +
    'dy)|ValueError(body)|start;body 7;caught ValueError(body)|ValueErr' +
    'or(body)',
    'ok reraise raise ValueError stack|start;body 7;caught ValueError(b' +
    'ody);below ValueError(body)|ValueError(body)|start;body 7;caught V' +
    'alueError(body);below ValueError(body)|ValueError(body)',
    'ok reraise raise ValueError decorator|start;call;caught ValueError' +
    '(body)|ValueError(body)|start;call;caught ValueError(body)|ValueEr' +
    'ror(body)',
    'ok reraise raise KeyError with|start;body 7;caught KeyError(body)|' +
    'KeyError(body)|start;body 7;caught KeyError(body)|KeyError(body)',
    'ok reraise raise KeyError stack|start;body 7;caught KeyError(body)' +
    ';below KeyError(body)|KeyError(body)|start;body 7;caught KeyError(' +
    'body);below KeyError(body)|KeyError(body)',
    'ok reraise raise KeyError decorator|start;call;caught KeyError(bod' +
    'y)|KeyError(body)|start;call;caught KeyError(body)|KeyError(body)',
    'ok reraise raise RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body)|RuntimeError(body)|start;body 7;caught RuntimeError(body)|' +
    'RuntimeError(body)',
    'ok reraise raise RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);below RuntimeError(body)|RuntimeError(body)|start;body 7;' +
    'caught RuntimeError(body);below RuntimeError(body)|RuntimeError(bo' +
    'dy)',
    'ok reraise raise RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body)|RuntimeError(body)|start;call;caught RuntimeError(body)' +
    '|RuntimeError(body)',
    'ok reraise yield pass with|start;body 7;after|RuntimeError(generat' +
    'or didn''t stop)|start;body 7;after|RuntimeError(generator didn''t' +
    ' stop)',
    'ok reraise yield pass stack|start;body 7;after;below RuntimeError(' +
    'generator didn''t stop)|RuntimeError(generator didn''t stop)|start' +
    ';body 7;after;below RuntimeError(generator didn''t stop)|RuntimeEr' +
    'ror(generator didn''t stop)',
    'ok reraise yield pass decorator|start;call;after|RuntimeError(gene' +
    'rator didn''t stop)|start;call;after|RuntimeError(generator didn''' +
    't stop)',
    'ok reraise yield ValueError with|start;body 7;caught ValueError(bo' +
    'dy)|ValueError(body)|start;body 7;caught ValueError(body)|ValueErr' +
    'or(body)',
    'ok reraise yield ValueError stack|start;body 7;caught ValueError(b' +
    'ody);below ValueError(body)|ValueError(body)|start;body 7;caught V' +
    'alueError(body);below ValueError(body)|ValueError(body)',
    'ok reraise yield ValueError decorator|start;call;caught ValueError' +
    '(body)|ValueError(body)|start;call;caught ValueError(body)|ValueEr' +
    'ror(body)',
    'ok reraise yield KeyError with|start;body 7;caught KeyError(body)|' +
    'KeyError(body)|start;body 7;caught KeyError(body)|KeyError(body)',
    'ok reraise yield KeyError stack|start;body 7;caught KeyError(body)' +
    ';below KeyError(body)|KeyError(body)|start;body 7;caught KeyError(' +
    'body);below KeyError(body)|KeyError(body)',
    'ok reraise yield KeyError decorator|start;call;caught KeyError(bod' +
    'y)|KeyError(body)|start;call;caught KeyError(body)|KeyError(body)',
    'ok reraise yield RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body)|RuntimeError(body)|start;body 7;caught RuntimeError(body)|' +
    'RuntimeError(body)',
    'ok reraise yield RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);below RuntimeError(body)|RuntimeError(body)|start;body 7;' +
    'caught RuntimeError(body);below RuntimeError(body)|RuntimeError(bo' +
    'dy)',
    'ok reraise yield RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body)|RuntimeError(body)|start;call;caught RuntimeError(body)' +
    '|RuntimeError(body)',
    'ok reraise dirty pass with|start;body 7;after|TypeError(cleanup)|s' +
    'tart;body 7;after|TypeError(cleanup)',
    'ok reraise dirty pass stack|start;body 7;after;below TypeError(cle' +
    'anup)|TypeError(cleanup)|start;body 7;after;below TypeError(cleanu' +
    'p)|TypeError(cleanup)',
    'ok reraise dirty pass decorator|start;call;after|TypeError(cleanup' +
    ')|start;call;after|TypeError(cleanup)',
    'ok reraise dirty ValueError with|start;body 7;caught ValueError(bo' +
    'dy)|ValueError(body)|start;body 7;caught ValueError(body)|ValueErr' +
    'or(body)',
    'ok reraise dirty ValueError stack|start;body 7;caught ValueError(b' +
    'ody);below ValueError(body)|ValueError(body)|start;body 7;caught V' +
    'alueError(body);below ValueError(body)|ValueError(body)',
    'ok reraise dirty ValueError decorator|start;call;caught ValueError' +
    '(body)|ValueError(body)|start;call;caught ValueError(body)|ValueEr' +
    'ror(body)',
    'ok reraise dirty KeyError with|start;body 7;caught KeyError(body)|' +
    'KeyError(body)|start;body 7;caught KeyError(body)|KeyError(body)',
    'ok reraise dirty KeyError stack|start;body 7;caught KeyError(body)' +
    ';below KeyError(body)|KeyError(body)|start;body 7;caught KeyError(' +
    'body);below KeyError(body)|KeyError(body)',
    'ok reraise dirty KeyError decorator|start;call;caught KeyError(bod' +
    'y)|KeyError(body)|start;call;caught KeyError(body)|KeyError(body)',
    'ok reraise dirty RuntimeError with|start;body 7;caught RuntimeErro' +
    'r(body)|RuntimeError(body)|start;body 7;caught RuntimeError(body)|' +
    'RuntimeError(body)',
    'ok reraise dirty RuntimeError stack|start;body 7;caught RuntimeErr' +
    'or(body);below RuntimeError(body)|RuntimeError(body)|start;body 7;' +
    'caught RuntimeError(body);below RuntimeError(body)|RuntimeError(bo' +
    'dy)',
    'ok reraise dirty RuntimeError decorator|start;call;caught RuntimeE' +
    'rror(body)|RuntimeError(body)|start;call;caught RuntimeError(body)' +
    '|RuntimeError(body)',
    'ok reraise stubborn pass with|start;body 7;after;closed by Generat' +
    'orExit|RuntimeError(generator ignored GeneratorExit)|start;body 7;' +
    'after;closed by GeneratorExit|RuntimeError(async generator ignored' +
    ' GeneratorExit)',
    'ok reraise stubborn pass stack|start;body 7;after;closed by Genera' +
    'torExit;below RuntimeError(generator ignored GeneratorExit)|Runtim' +
    'eError(generator ignored GeneratorExit)|start;body 7;after;closed ' +
    'by GeneratorExit;below RuntimeError(async generator ignored Genera' +
    'torExit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok reraise stubborn pass decorator|start;call;after;closed by Gene' +
    'ratorExit|RuntimeError(generator ignored GeneratorExit)|start;call' +
    ';after;closed by GeneratorExit|RuntimeError(async generator ignore' +
    'd GeneratorExit)',
    'ok reraise stubborn ValueError with|start;body 7;caught ValueError' +
    '(body)|ValueError(body)|start;body 7;caught ValueError(body)|Value' +
    'Error(body)',
    'ok reraise stubborn ValueError stack|start;body 7;caught ValueErro' +
    'r(body);below ValueError(body)|ValueError(body)|start;body 7;caugh' +
    't ValueError(body);below ValueError(body)|ValueError(body)',
    'ok reraise stubborn ValueError decorator|start;call;caught ValueEr' +
    'ror(body)|ValueError(body)|start;call;caught ValueError(body)|Valu' +
    'eError(body)',
    'ok reraise stubborn KeyError with|start;body 7;caught KeyError(bod' +
    'y)|KeyError(body)|start;body 7;caught KeyError(body)|KeyError(body' +
    ')',
    'ok reraise stubborn KeyError stack|start;body 7;caught KeyError(bo' +
    'dy);below KeyError(body)|KeyError(body)|start;body 7;caught KeyErr' +
    'or(body);below KeyError(body)|KeyError(body)',
    'ok reraise stubborn KeyError decorator|start;call;caught KeyError(' +
    'body)|KeyError(body)|start;call;caught KeyError(body)|KeyError(bod' +
    'y)',
    'ok reraise stubborn RuntimeError with|start;body 7;caught RuntimeE' +
    'rror(body)|RuntimeError(body)|start;body 7;caught RuntimeError(bod' +
    'y)|RuntimeError(body)',
    'ok reraise stubborn RuntimeError stack|start;body 7;caught Runtime' +
    'Error(body);below RuntimeError(body)|RuntimeError(body)|start;body' +
    ' 7;caught RuntimeError(body);below RuntimeError(body)|RuntimeError' +
    '(body)',
    'ok reraise stubborn RuntimeError decorator|start;call;caught Runti' +
    'meError(body)|RuntimeError(body)|start;call;caught RuntimeError(bo' +
    'dy)|RuntimeError(body)',
    'ok new end pass with|start;body 7;after|ok|start;body 7;after|ok',
    'ok new end pass stack|start;body 7;after;below None|ok|start;body ' +
    '7;after;below None|ok',
    'ok new end pass decorator|start;call;after;second;start;call;after' +
    '|ok|start;call;after;second;start;call;after|ok',
    'ok new end ValueError with|start;body 7|TypeError(new)|start;body ' +
    '7|TypeError(new)',
    'ok new end ValueError stack|start;body 7;below TypeError(new)|Type' +
    'Error(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new end ValueError decorator|start;call|TypeError(new)|start;ca' +
    'll|TypeError(new)',
    'ok new end KeyError with|start;body 7|TypeError(new)|start;body 7|' +
    'TypeError(new)',
    'ok new end KeyError stack|start;body 7;below TypeError(new)|TypeEr' +
    'ror(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new end KeyError decorator|start;call|TypeError(new)|start;call' +
    '|TypeError(new)',
    'ok new end RuntimeError with|start;body 7|TypeError(new)|start;bod' +
    'y 7|TypeError(new)',
    'ok new end RuntimeError stack|start;body 7;below TypeError(new)|Ty' +
    'peError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new end RuntimeError decorator|start;call|TypeError(new)|start;' +
    'call|TypeError(new)',
    'ok new raise pass with|start;body 7;after|LookupError(after)|start' +
    ';body 7;after|LookupError(after)',
    'ok new raise pass stack|start;body 7;after;below LookupError(after' +
    ')|LookupError(after)|start;body 7;after;below LookupError(after)|L' +
    'ookupError(after)',
    'ok new raise pass decorator|start;call;after|LookupError(after)|st' +
    'art;call;after|LookupError(after)',
    'ok new raise ValueError with|start;body 7|TypeError(new)|start;bod' +
    'y 7|TypeError(new)',
    'ok new raise ValueError stack|start;body 7;below TypeError(new)|Ty' +
    'peError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new raise ValueError decorator|start;call|TypeError(new)|start;' +
    'call|TypeError(new)',
    'ok new raise KeyError with|start;body 7|TypeError(new)|start;body ' +
    '7|TypeError(new)',
    'ok new raise KeyError stack|start;body 7;below TypeError(new)|Type' +
    'Error(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new raise KeyError decorator|start;call|TypeError(new)|start;ca' +
    'll|TypeError(new)',
    'ok new raise RuntimeError with|start;body 7|TypeError(new)|start;b' +
    'ody 7|TypeError(new)',
    'ok new raise RuntimeError stack|start;body 7;below TypeError(new)|' +
    'TypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new raise RuntimeError decorator|start;call|TypeError(new)|star' +
    't;call|TypeError(new)',
    'ok new yield pass with|start;body 7;after|RuntimeError(generator d' +
    'idn''t stop)|start;body 7;after|RuntimeError(generator didn''t sto' +
    'p)',
    'ok new yield pass stack|start;body 7;after;below RuntimeError(gene' +
    'rator didn''t stop)|RuntimeError(generator didn''t stop)|start;bod' +
    'y 7;after;below RuntimeError(generator didn''t stop)|RuntimeError(' +
    'generator didn''t stop)',
    'ok new yield pass decorator|start;call;after|RuntimeError(generato' +
    'r didn''t stop)|start;call;after|RuntimeError(generator didn''t st' +
    'op)',
    'ok new yield ValueError with|start;body 7|TypeError(new)|start;bod' +
    'y 7|TypeError(new)',
    'ok new yield ValueError stack|start;body 7;below TypeError(new)|Ty' +
    'peError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new yield ValueError decorator|start;call|TypeError(new)|start;' +
    'call|TypeError(new)',
    'ok new yield KeyError with|start;body 7|TypeError(new)|start;body ' +
    '7|TypeError(new)',
    'ok new yield KeyError stack|start;body 7;below TypeError(new)|Type' +
    'Error(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new yield KeyError decorator|start;call|TypeError(new)|start;ca' +
    'll|TypeError(new)',
    'ok new yield RuntimeError with|start;body 7|TypeError(new)|start;b' +
    'ody 7|TypeError(new)',
    'ok new yield RuntimeError stack|start;body 7;below TypeError(new)|' +
    'TypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new yield RuntimeError decorator|start;call|TypeError(new)|star' +
    't;call|TypeError(new)',
    'ok new dirty pass with|start;body 7;after|TypeError(cleanup)|start' +
    ';body 7;after|TypeError(cleanup)',
    'ok new dirty pass stack|start;body 7;after;below TypeError(cleanup' +
    ')|TypeError(cleanup)|start;body 7;after;below TypeError(cleanup)|T' +
    'ypeError(cleanup)',
    'ok new dirty pass decorator|start;call;after|TypeError(cleanup)|st' +
    'art;call;after|TypeError(cleanup)',
    'ok new dirty ValueError with|start;body 7|TypeError(new)|start;bod' +
    'y 7|TypeError(new)',
    'ok new dirty ValueError stack|start;body 7;below TypeError(new)|Ty' +
    'peError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new dirty ValueError decorator|start;call|TypeError(new)|start;' +
    'call|TypeError(new)',
    'ok new dirty KeyError with|start;body 7|TypeError(new)|start;body ' +
    '7|TypeError(new)',
    'ok new dirty KeyError stack|start;body 7;below TypeError(new)|Type' +
    'Error(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new dirty KeyError decorator|start;call|TypeError(new)|start;ca' +
    'll|TypeError(new)',
    'ok new dirty RuntimeError with|start;body 7|TypeError(new)|start;b' +
    'ody 7|TypeError(new)',
    'ok new dirty RuntimeError stack|start;body 7;below TypeError(new)|' +
    'TypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new dirty RuntimeError decorator|start;call|TypeError(new)|star' +
    't;call|TypeError(new)',
    'ok new stubborn pass with|start;body 7;after;closed by GeneratorEx' +
    'it|RuntimeError(generator ignored GeneratorExit)|start;body 7;afte' +
    'r;closed by GeneratorExit|RuntimeError(async generator ignored Gen' +
    'eratorExit)',
    'ok new stubborn pass stack|start;body 7;after;closed by GeneratorE' +
    'xit;below RuntimeError(generator ignored GeneratorExit)|RuntimeErr' +
    'or(generator ignored GeneratorExit)|start;body 7;after;closed by G' +
    'eneratorExit;below RuntimeError(async generator ignored GeneratorE' +
    'xit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok new stubborn pass decorator|start;call;after;closed by Generato' +
    'rExit|RuntimeError(generator ignored GeneratorExit)|start;call;aft' +
    'er;closed by GeneratorExit|RuntimeError(async generator ignored Ge' +
    'neratorExit)',
    'ok new stubborn ValueError with|start;body 7|TypeError(new)|start;' +
    'body 7|TypeError(new)',
    'ok new stubborn ValueError stack|start;body 7;below TypeError(new)' +
    '|TypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new stubborn ValueError decorator|start;call|TypeError(new)|sta' +
    'rt;call|TypeError(new)',
    'ok new stubborn KeyError with|start;body 7|TypeError(new)|start;bo' +
    'dy 7|TypeError(new)',
    'ok new stubborn KeyError stack|start;body 7;below TypeError(new)|T' +
    'ypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new stubborn KeyError decorator|start;call|TypeError(new)|start' +
    ';call|TypeError(new)',
    'ok new stubborn RuntimeError with|start;body 7|TypeError(new)|star' +
    't;body 7|TypeError(new)',
    'ok new stubborn RuntimeError stack|start;body 7;below TypeError(ne' +
    'w)|TypeError(new)|start;body 7;below TypeError(new)|TypeError(new)',
    'ok new stubborn RuntimeError decorator|start;call|TypeError(new)|s' +
    'tart;call|TypeError(new)',
    'ok same end pass with|start;body 7;after|ok|start;body 7;after|ok',
    'ok same end pass stack|start;body 7;after;below None|ok|start;body' +
    ' 7;after;below None|ok',
    'ok same end pass decorator|start;call;after;second;start;call;afte' +
    'r|ok|start;call;after;second;start;call;after|ok',
    'ok same end ValueError with|start;body 7;again|ValueError(body)|st' +
    'art;body 7;again|ValueError(body)',
    'ok same end ValueError stack|start;body 7;again;below ValueError(b' +
    'ody)|ValueError(body)|start;body 7;again;below ValueError(body)|Va' +
    'lueError(body)',
    'ok same end ValueError decorator|start;call;again|ValueError(body)' +
    '|start;call;again|ValueError(body)',
    'ok same end KeyError with|start;body 7;again|KeyError(body)|start;' +
    'body 7;again|KeyError(body)',
    'ok same end KeyError stack|start;body 7;again;below KeyError(body)' +
    '|KeyError(body)|start;body 7;again;below KeyError(body)|KeyError(b' +
    'ody)',
    'ok same end KeyError decorator|start;call;again|KeyError(body)|sta' +
    'rt;call;again|KeyError(body)',
    'ok same end RuntimeError with|start;body 7;again|RuntimeError(body' +
    ')|start;body 7;again|RuntimeError(body)',
    'ok same end RuntimeError stack|start;body 7;again;below RuntimeErr' +
    'or(body)|RuntimeError(body)|start;body 7;again;below RuntimeError(' +
    'body)|RuntimeError(body)',
    'ok same end RuntimeError decorator|start;call;again|RuntimeError(b' +
    'ody)|start;call;again|RuntimeError(body)',
    'ok same raise pass with|start;body 7;after|LookupError(after)|star' +
    't;body 7;after|LookupError(after)',
    'ok same raise pass stack|start;body 7;after;below LookupError(afte' +
    'r)|LookupError(after)|start;body 7;after;below LookupError(after)|' +
    'LookupError(after)',
    'ok same raise pass decorator|start;call;after|LookupError(after)|s' +
    'tart;call;after|LookupError(after)',
    'ok same raise ValueError with|start;body 7;again|ValueError(body)|' +
    'start;body 7;again|ValueError(body)',
    'ok same raise ValueError stack|start;body 7;again;below ValueError' +
    '(body)|ValueError(body)|start;body 7;again;below ValueError(body)|' +
    'ValueError(body)',
    'ok same raise ValueError decorator|start;call;again|ValueError(bod' +
    'y)|start;call;again|ValueError(body)',
    'ok same raise KeyError with|start;body 7;again|KeyError(body)|star' +
    't;body 7;again|KeyError(body)',
    'ok same raise KeyError stack|start;body 7;again;below KeyError(bod' +
    'y)|KeyError(body)|start;body 7;again;below KeyError(body)|KeyError' +
    '(body)',
    'ok same raise KeyError decorator|start;call;again|KeyError(body)|s' +
    'tart;call;again|KeyError(body)',
    'ok same raise RuntimeError with|start;body 7;again|RuntimeError(bo' +
    'dy)|start;body 7;again|RuntimeError(body)',
    'ok same raise RuntimeError stack|start;body 7;again;below RuntimeE' +
    'rror(body)|RuntimeError(body)|start;body 7;again;below RuntimeErro' +
    'r(body)|RuntimeError(body)',
    'ok same raise RuntimeError decorator|start;call;again|RuntimeError' +
    '(body)|start;call;again|RuntimeError(body)',
    'ok same yield pass with|start;body 7;after|RuntimeError(generator ' +
    'didn''t stop)|start;body 7;after|RuntimeError(generator didn''t st' +
    'op)',
    'ok same yield pass stack|start;body 7;after;below RuntimeError(gen' +
    'erator didn''t stop)|RuntimeError(generator didn''t stop)|start;bo' +
    'dy 7;after;below RuntimeError(generator didn''t stop)|RuntimeError' +
    '(generator didn''t stop)',
    'ok same yield pass decorator|start;call;after|RuntimeError(generat' +
    'or didn''t stop)|start;call;after|RuntimeError(generator didn''t s' +
    'top)',
    'ok same yield ValueError with|start;body 7;again|ValueError(body)|' +
    'start;body 7;again|ValueError(body)',
    'ok same yield ValueError stack|start;body 7;again;below ValueError' +
    '(body)|ValueError(body)|start;body 7;again;below ValueError(body)|' +
    'ValueError(body)',
    'ok same yield ValueError decorator|start;call;again|ValueError(bod' +
    'y)|start;call;again|ValueError(body)',
    'ok same yield KeyError with|start;body 7;again|KeyError(body)|star' +
    't;body 7;again|KeyError(body)',
    'ok same yield KeyError stack|start;body 7;again;below KeyError(bod' +
    'y)|KeyError(body)|start;body 7;again;below KeyError(body)|KeyError' +
    '(body)',
    'ok same yield KeyError decorator|start;call;again|KeyError(body)|s' +
    'tart;call;again|KeyError(body)',
    'ok same yield RuntimeError with|start;body 7;again|RuntimeError(bo' +
    'dy)|start;body 7;again|RuntimeError(body)',
    'ok same yield RuntimeError stack|start;body 7;again;below RuntimeE' +
    'rror(body)|RuntimeError(body)|start;body 7;again;below RuntimeErro' +
    'r(body)|RuntimeError(body)',
    'ok same yield RuntimeError decorator|start;call;again|RuntimeError' +
    '(body)|start;call;again|RuntimeError(body)',
    'ok same dirty pass with|start;body 7;after|TypeError(cleanup)|star' +
    't;body 7;after|TypeError(cleanup)',
    'ok same dirty pass stack|start;body 7;after;below TypeError(cleanu' +
    'p)|TypeError(cleanup)|start;body 7;after;below TypeError(cleanup)|' +
    'TypeError(cleanup)',
    'ok same dirty pass decorator|start;call;after|TypeError(cleanup)|s' +
    'tart;call;after|TypeError(cleanup)',
    'ok same dirty ValueError with|start;body 7;again|ValueError(body)|' +
    'start;body 7;again|ValueError(body)',
    'ok same dirty ValueError stack|start;body 7;again;below ValueError' +
    '(body)|ValueError(body)|start;body 7;again;below ValueError(body)|' +
    'ValueError(body)',
    'ok same dirty ValueError decorator|start;call;again|ValueError(bod' +
    'y)|start;call;again|ValueError(body)',
    'ok same dirty KeyError with|start;body 7;again|KeyError(body)|star' +
    't;body 7;again|KeyError(body)',
    'ok same dirty KeyError stack|start;body 7;again;below KeyError(bod' +
    'y)|KeyError(body)|start;body 7;again;below KeyError(body)|KeyError' +
    '(body)',
    'ok same dirty KeyError decorator|start;call;again|KeyError(body)|s' +
    'tart;call;again|KeyError(body)',
    'ok same dirty RuntimeError with|start;body 7;again|RuntimeError(bo' +
    'dy)|start;body 7;again|RuntimeError(body)',
    'ok same dirty RuntimeError stack|start;body 7;again;below RuntimeE' +
    'rror(body)|RuntimeError(body)|start;body 7;again;below RuntimeErro' +
    'r(body)|RuntimeError(body)',
    'ok same dirty RuntimeError decorator|start;call;again|RuntimeError' +
    '(body)|start;call;again|RuntimeError(body)',
    'ok same stubborn pass with|start;body 7;after;closed by GeneratorE' +
    'xit|RuntimeError(generator ignored GeneratorExit)|start;body 7;aft' +
    'er;closed by GeneratorExit|RuntimeError(async generator ignored Ge' +
    'neratorExit)',
    'ok same stubborn pass stack|start;body 7;after;closed by Generator' +
    'Exit;below RuntimeError(generator ignored GeneratorExit)|RuntimeEr' +
    'ror(generator ignored GeneratorExit)|start;body 7;after;closed by ' +
    'GeneratorExit;below RuntimeError(async generator ignored Generator' +
    'Exit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok same stubborn pass decorator|start;call;after;closed by Generat' +
    'orExit|RuntimeError(generator ignored GeneratorExit)|start;call;af' +
    'ter;closed by GeneratorExit|RuntimeError(async generator ignored G' +
    'eneratorExit)',
    'ok same stubborn ValueError with|start;body 7;again|ValueError(bod' +
    'y)|start;body 7;again|ValueError(body)',
    'ok same stubborn ValueError stack|start;body 7;again;below ValueEr' +
    'ror(body)|ValueError(body)|start;body 7;again;below ValueError(bod' +
    'y)|ValueError(body)',
    'ok same stubborn ValueError decorator|start;call;again|ValueError(' +
    'body)|start;call;again|ValueError(body)',
    'ok same stubborn KeyError with|start;body 7;again|KeyError(body)|s' +
    'tart;body 7;again|KeyError(body)',
    'ok same stubborn KeyError stack|start;body 7;again;below KeyError(' +
    'body)|KeyError(body)|start;body 7;again;below KeyError(body)|KeyEr' +
    'ror(body)',
    'ok same stubborn KeyError decorator|start;call;again|KeyError(body' +
    ')|start;call;again|KeyError(body)',
    'ok same stubborn RuntimeError with|start;body 7;again|RuntimeError' +
    '(body)|start;body 7;again|RuntimeError(body)',
    'ok same stubborn RuntimeError stack|start;body 7;again;below Runti' +
    'meError(body)|RuntimeError(body)|start;body 7;again;below RuntimeE' +
    'rror(body)|RuntimeError(body)',
    'ok same stubborn RuntimeError decorator|start;call;again|RuntimeEr' +
    'ror(body)|start;call;again|RuntimeError(body)',
    'ok only end pass with|start;body 7;after|ok|start;body 7;after|ok',
    'ok only end pass stack|start;body 7;after;below None|ok|start;body' +
    ' 7;after;below None|ok',
    'ok only end pass decorator|start;call;after;second;start;call;afte' +
    'r|ok|start;call;after;second;start;call;after|ok',
    'ok only end ValueError with|start;body 7;only;after|ok|start;body ' +
    '7;only;after|ok',
    'ok only end ValueError stack|start;body 7;only;after;below None|ok' +
    '|start;body 7;only;after;below None|ok',
    'ok only end ValueError decorator|start;call;only;after;second;star' +
    't;call;only;after|ok|start;call;only;after;second;start;call;only;' +
    'after|ok',
    'ok only end KeyError with|start;body 7|KeyError(body)|start;body 7' +
    '|KeyError(body)',
    'ok only end KeyError stack|start;body 7;below KeyError(body)|KeyEr' +
    'ror(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok only end KeyError decorator|start;call|KeyError(body)|start;cal' +
    'l|KeyError(body)',
    'ok only end RuntimeError with|start;body 7|RuntimeError(body)|star' +
    't;body 7|RuntimeError(body)',
    'ok only end RuntimeError stack|start;body 7;below RuntimeError(bod' +
    'y)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runtim' +
    'eError(body)',
    'ok only end RuntimeError decorator|start;call|RuntimeError(body)|s' +
    'tart;call|RuntimeError(body)',
    'ok only raise pass with|start;body 7;after|LookupError(after)|star' +
    't;body 7;after|LookupError(after)',
    'ok only raise pass stack|start;body 7;after;below LookupError(afte' +
    'r)|LookupError(after)|start;body 7;after;below LookupError(after)|' +
    'LookupError(after)',
    'ok only raise pass decorator|start;call;after|LookupError(after)|s' +
    'tart;call;after|LookupError(after)',
    'ok only raise ValueError with|start;body 7;only;after|LookupError(' +
    'after)|start;body 7;only;after|LookupError(after)',
    'ok only raise ValueError stack|start;body 7;only;after;below Looku' +
    'pError(after)|LookupError(after)|start;body 7;only;after;below Loo' +
    'kupError(after)|LookupError(after)',
    'ok only raise ValueError decorator|start;call;only;after|LookupErr' +
    'or(after)|start;call;only;after|LookupError(after)',
    'ok only raise KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok only raise KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok only raise KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok only raise RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok only raise RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok only raise RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok only yield pass with|start;body 7;after|RuntimeError(generator ' +
    'didn''t stop)|start;body 7;after|RuntimeError(generator didn''t st' +
    'op)',
    'ok only yield pass stack|start;body 7;after;below RuntimeError(gen' +
    'erator didn''t stop)|RuntimeError(generator didn''t stop)|start;bo' +
    'dy 7;after;below RuntimeError(generator didn''t stop)|RuntimeError' +
    '(generator didn''t stop)',
    'ok only yield pass decorator|start;call;after|RuntimeError(generat' +
    'or didn''t stop)|start;call;after|RuntimeError(generator didn''t s' +
    'top)',
    'ok only yield ValueError with|start;body 7;only;after|RuntimeError' +
    '(generator didn''t stop after throw())|start;body 7;only;after|Run' +
    'timeError(generator didn''t stop after athrow())',
    'ok only yield ValueError stack|start;body 7;only;after;below Runti' +
    'meError(generator didn''t stop after throw())|RuntimeError(generat' +
    'or didn''t stop after throw())|start;body 7;only;after;below Runti' +
    'meError(generator didn''t stop after athrow())|RuntimeError(genera' +
    'tor didn''t stop after athrow())',
    'ok only yield ValueError decorator|start;call;only;after|RuntimeEr' +
    'ror(generator didn''t stop after throw())|start;call;only;after|Ru' +
    'ntimeError(generator didn''t stop after athrow())',
    'ok only yield KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok only yield KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok only yield KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok only yield RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok only yield RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok only yield RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok only dirty pass with|start;body 7;after|TypeError(cleanup)|star' +
    't;body 7;after|TypeError(cleanup)',
    'ok only dirty pass stack|start;body 7;after;below TypeError(cleanu' +
    'p)|TypeError(cleanup)|start;body 7;after;below TypeError(cleanup)|' +
    'TypeError(cleanup)',
    'ok only dirty pass decorator|start;call;after|TypeError(cleanup)|s' +
    'tart;call;after|TypeError(cleanup)',
    'ok only dirty ValueError with|start;body 7;only;after|TypeError(cl' +
    'eanup)|start;body 7;only;after|TypeError(cleanup)',
    'ok only dirty ValueError stack|start;body 7;only;after;below TypeE' +
    'rror(cleanup)|TypeError(cleanup)|start;body 7;only;after;below Typ' +
    'eError(cleanup)|TypeError(cleanup)',
    'ok only dirty ValueError decorator|start;call;only;after|TypeError' +
    '(cleanup)|start;call;only;after|TypeError(cleanup)',
    'ok only dirty KeyError with|start;body 7|KeyError(body)|start;body' +
    ' 7|KeyError(body)',
    'ok only dirty KeyError stack|start;body 7;below KeyError(body)|Key' +
    'Error(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok only dirty KeyError decorator|start;call|KeyError(body)|start;c' +
    'all|KeyError(body)',
    'ok only dirty RuntimeError with|start;body 7|RuntimeError(body)|st' +
    'art;body 7|RuntimeError(body)',
    'ok only dirty RuntimeError stack|start;body 7;below RuntimeError(b' +
    'ody)|RuntimeError(body)|start;body 7;below RuntimeError(body)|Runt' +
    'imeError(body)',
    'ok only dirty RuntimeError decorator|start;call|RuntimeError(body)' +
    '|start;call|RuntimeError(body)',
    'ok only stubborn pass with|start;body 7;after;closed by GeneratorE' +
    'xit|RuntimeError(generator ignored GeneratorExit)|start;body 7;aft' +
    'er;closed by GeneratorExit|RuntimeError(async generator ignored Ge' +
    'neratorExit)',
    'ok only stubborn pass stack|start;body 7;after;closed by Generator' +
    'Exit;below RuntimeError(generator ignored GeneratorExit)|RuntimeEr' +
    'ror(generator ignored GeneratorExit)|start;body 7;after;closed by ' +
    'GeneratorExit;below RuntimeError(async generator ignored Generator' +
    'Exit)|RuntimeError(async generator ignored GeneratorExit)',
    'ok only stubborn pass decorator|start;call;after;closed by Generat' +
    'orExit|RuntimeError(generator ignored GeneratorExit)|start;call;af' +
    'ter;closed by GeneratorExit|RuntimeError(async generator ignored G' +
    'eneratorExit)',
    'ok only stubborn ValueError with|start;body 7;only;after;closed by' +
    ' GeneratorExit|RuntimeError(generator ignored GeneratorExit)|start' +
    ';body 7;only;after;closed by GeneratorExit|RuntimeError(async gene' +
    'rator ignored GeneratorExit)',
    'ok only stubborn ValueError stack|start;body 7;only;after;closed b' +
    'y GeneratorExit;below RuntimeError(generator ignored GeneratorExit' +
    ')|RuntimeError(generator ignored GeneratorExit)|start;body 7;only;' +
    'after;closed by GeneratorExit;below RuntimeError(async generator i' +
    'gnored GeneratorExit)|RuntimeError(async generator ignored Generat' +
    'orExit)',
    'ok only stubborn ValueError decorator|start;call;only;after;closed' +
    ' by GeneratorExit|RuntimeError(generator ignored GeneratorExit)|st' +
    'art;call;only;after;closed by GeneratorExit|RuntimeError(async gen' +
    'erator ignored GeneratorExit)',
    'ok only stubborn KeyError with|start;body 7|KeyError(body)|start;b' +
    'ody 7|KeyError(body)',
    'ok only stubborn KeyError stack|start;body 7;below KeyError(body)|' +
    'KeyError(body)|start;body 7;below KeyError(body)|KeyError(body)',
    'ok only stubborn KeyError decorator|start;call|KeyError(body)|star' +
    't;call|KeyError(body)',
    'ok only stubborn RuntimeError with|start;body 7|RuntimeError(body)' +
    '|start;body 7|RuntimeError(body)',
    'ok only stubborn RuntimeError stack|start;body 7;below RuntimeErro' +
    'r(body)|RuntimeError(body)|start;body 7;below RuntimeError(body)|R' +
    'untimeError(body)',
    'ok only stubborn RuntimeError decorator|start;call|RuntimeError(bo' +
    'dy)|start;call|RuntimeError(body)',
    'raise none end pass with|start|LookupError(setup)|start|LookupErro' +
    'r(setup)',
    'raise none end pass stack|start;below LookupError(setup)|LookupErr' +
    'or(setup)|start;below LookupError(setup)|LookupError(setup)',
    'raise none end pass decorator|start|LookupError(setup)|start|Looku' +
    'pError(setup)',
    'raise none end ValueError with|start|LookupError(setup)|start|Look' +
    'upError(setup)',
    'raise none end ValueError stack|start;below LookupError(setup)|Loo' +
    'kupError(setup)|start;below LookupError(setup)|LookupError(setup)',
    'raise none end ValueError decorator|start|LookupError(setup)|start' +
    '|LookupError(setup)',
    'raise none end KeyError with|start|LookupError(setup)|start|Lookup' +
    'Error(setup)',
    'raise none end KeyError stack|start;below LookupError(setup)|Looku' +
    'pError(setup)|start;below LookupError(setup)|LookupError(setup)',
    'raise none end KeyError decorator|start|LookupError(setup)|start|L' +
    'ookupError(setup)',
    'raise none end RuntimeError with|start|LookupError(setup)|start|Lo' +
    'okupError(setup)',
    'raise none end RuntimeError stack|start;below LookupError(setup)|L' +
    'ookupError(setup)|start;below LookupError(setup)|LookupError(setup' +
    ')',
    'raise none end RuntimeError decorator|start|LookupError(setup)|sta' +
    'rt|LookupError(setup)',
    'noyield none end pass with|start|RuntimeError(generator didn''t yi' +
    'eld)|start|RuntimeError(generator didn''t yield)',
    'noyield none end pass stack|start;below RuntimeError(generator did' +
    'n''t yield)|RuntimeError(generator didn''t yield)|start;below Runt' +
    'imeError(generator didn''t yield)|RuntimeError(generator didn''t y' +
    'ield)',
    'noyield none end pass decorator|start|RuntimeError(generator didn''' +
    't yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end ValueError with|start|RuntimeError(generator didn' +
    '''t yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end ValueError stack|start;below RuntimeError(generat' +
    'or didn''t yield)|RuntimeError(generator didn''t yield)|start;belo' +
    'w RuntimeError(generator didn''t yield)|RuntimeError(generator did' +
    'n''t yield)',
    'noyield none end ValueError decorator|start|RuntimeError(generator' +
    ' didn''t yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end KeyError with|start|RuntimeError(generator didn''' +
    't yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end KeyError stack|start;below RuntimeError(generator' +
    ' didn''t yield)|RuntimeError(generator didn''t yield)|start;below ' +
    'RuntimeError(generator didn''t yield)|RuntimeError(generator didn''' +
    't yield)',
    'noyield none end KeyError decorator|start|RuntimeError(generator d' +
    'idn''t yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end RuntimeError with|start|RuntimeError(generator di' +
    'dn''t yield)|start|RuntimeError(generator didn''t yield)',
    'noyield none end RuntimeError stack|start;below RuntimeError(gener' +
    'ator didn''t yield)|RuntimeError(generator didn''t yield)|start;be' +
    'low RuntimeError(generator didn''t yield)|RuntimeError(generator d' +
    'idn''t yield)',
    'noyield none end RuntimeError decorator|start|RuntimeError(generat' +
    'or didn''t yield)|start|RuntimeError(generator didn''t yield)');
