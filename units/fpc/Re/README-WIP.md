# WIP: re full port (branch wip-re, 2026-12-11)

Half-finished transliteration of CPython 3.12 `re` (parser + generated
Unicode tables), parked here so it isn't lost with /tmp.

State:
- `ReTables.pas` — complete, compiles (from CPython 3.12 unicodedata +
  `_casefix.py`): Nd/word/space ranges, simple case mappings.
- `ReParser.pas` — partial: tokeniser, parse state, GetWidth, class
  escapes and `\N{...}` lookup stub. Does not compile yet
  (`RE_UNICODE_NAMES` referenced but not defined) and the main
  `_parse`/`_parse_sub` body is not yet written.
- Not present yet: compiler (`_compiler.py`), VM (`_sre` semantics),
  public `Pattern`/`Match` API in `Re.pas`, tests.

Resume plan: finish parser per `_parser.py`, compiler to an internal
bytecode (sre-opcode-shaped), backtracking VM, then differential-test
against CPython 3.12 `re` (random + curated patterns). See the main
branch NOTHING of this is merged; `main` has no Re unit.
