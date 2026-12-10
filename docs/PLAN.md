# Project Plan

## Goal

Principally a **data-science-grade Pascal stack**: the portable heart of the
Python standard library, then our own infrastructure, working toward a
NumPy/Pandas-class stack in Pascal — in four dialect targets (FPC reference,
plus Lisa, Mac, and Turbo Pascal down-ports). A second field of interest:
**I/O, electronics (MicroPython-style), networking and internet**, to support
the Mac–Pi telnet/streaming harness work on Lisa and Mac environments.

## Doctrine notes

- **Port in full, even where FPC duplicates the functionality.** The FPC unit
  is the reference for all four targets; Turbo/Lisa/Mac Pascal lack FPC's
  equivalents, so duplication in FPC is not a reason to trim a port
  (e.g. MathX is a FULL math port, not a gaps-only unit).
- See ARCHITECTURE.md for the four-target layout, prefix rules, and the
  portable-core + backend/veneer split.

## Field A: data science (principal)

| Priority | Python module | Pascal unit | Extent |
| --- | --- | --- | --- |
| 1 | statistics | Statistics | Full |
| 1 | random | RandomX | Full (MT19937, bit-identical) |
| 1 | heapq | Heap | Full |
| 1 | bisect | Bisect | Full |
| 1 | math | MathX | **Full** (all four targets need it) |
| 1 | array | ArrayX | Full (ndarray warm-up) |
| 2 | itertools | IterUtils | Full |
| 2 | base64 | Base64 | Partial (b64/b32/b32hex/b16; no a85/b85, no legacy uu/xx, no file helpers) |
| 2 | functools | FunctUtils | Partial (reduce, partial, cmp_to_key) |
| 2 | json | Json | Partial (parse/dump core) |
| 2 | csv | Csv | Full |
| 2 | struct | Struct | Full (binary pack/unpack) |
| 3 | datetime (core) | DateTimeX | Partial (no tz database) |
| 3 | collections | CollectionsX (+HashMap prereq) | Partial |
| 3 | fractions | Fractions (needs BigNum) | Full after BigNum |
| 3 | decimal | DecimalX | Done (see NOTICE.md) |

Own infrastructure (not ports): **BigNum**, **HashMap**, **NDArray** (M7),
**Tables/DataFrame core** (M9+, column-oriented, designed for group-by),
**FormatX** (string building).

## Field B: I/O, electronics, networking, internet

Supports the Mac–Pi project (classic Mac telnet client + Pi streaming
harness) and MicroPython-style electronics work.

| Priority | Python source | Pascal unit | Extent |
| --- | --- | --- | --- |
| 1 | telnetlib (reference impl) | TelnetX | Full protocol core: IAC parser, option negotiation; + VT100-family terminal-emulation core |
| 1 | io (concepts) | StreamX | Buffered byte-stream abstraction (read/write/peek/flush) that transports and protocols sit on |
| 2 | socket (API shape) | NetX | Thin socket-style API, per-target transports: FPC Sockets / MacTCP / Lisa serial |
| 2 | machine, time (MicroPython) | MachineX | HAL: digital I/O, timing/pulse measurement, delays — portable interface, per-target hardware backends |

Doctrine for this field: protocol and state-machine logic is the portable
core (translatable to all four dialects); transports and hardware are
per-target backends behind a declared interface, exactly like the veneer
pattern (core never knows which wire it is on).

Off-limits for now: CPython-runtime-bound modules, OS-specific GUI plumbing,
`re` (revisit last), full SciPy/HTTP/database stacks until the base is mature.

## Milestones

- **M0: Scaffold** (done 2026-12-06).
- **M1: First port end-to-end** — Statistics (translate `Lib/statistics.py`),
  proving the workflow incl. NOTICE.md. **v0.1 done 2026-12-06**: compiles
  warning-free (FPC 3.2.2), 47/47 known-answer tests pass (see NOTICE.md
  compile-fix note). Float-only scope; NormalDist/Spearman/StringX mode deferred.
- **M2: Numeric base** — Statistics, RandomX, Heap, Bisect, MathX, ArrayX.
  Statistics v0.1, Bisect v0.1, Heap v0.1, MathX v0.1 and RandomX v0.1 done 2026-12-06 (see NOTICE.md).
  **M2 complete 2026-12-06** with ArrayX v0.1 (see NOTICE.md).
- **M3: Golden-test harness** — `src/golddump`: Python 3 generates
  known-answer files; Pascal tests diff against them. RandomX bit-identical.
  **Done 2026-12-06** (`src/golddump.py` + `src/goldens/statistics.txt`;
  further modules' golden files are added as their tests are regenerated).
- **M4: Iteration + interchange** — IterUtils, FunctUtils, Json, Csv, Struct.
- **M5: Data structures** — HashMap, then CollectionsX; BigNum, then Fractions.
- **M6: Time series base** — DateTimeX. **Done 2026-12-06** (see NOTICE.md).
- **M7: Array/matrix infrastructure** — NDArray (own design, NumPy-shaped).
  **Core done 2026-12-06** (see NOTICE.md): float64 contiguous arrays,
  broadcasting, reductions, reshape/transpose/concat/matmul.
- **M8: Networking core** — StreamX, TelnetX (feeds Mac–Pi Phase 1), then
  NetX and MachineX with the first per-target backends. **Portable cores
  done 2026-12-06** (see NOTICE.md): StreamX/TelnetX, NetX loopback
  transport, MachineX simulated HAL. Per-target wire/hardware backends
  remain subsequent work. **First real backend done 2026-12-10**:
  NetXSockets (TCP/IPv4 over FPC Sockets/BaseUnix) behind the new
  NetX transport seam; HarnessX sessions now run end-to-end over real
  loopback TCP (see NOTICE.md). Lisa serial transport seam also defined
  2026-12-10 (`lisa_serial`, emulator-bridge shape; see NOTICE.md).
- **M9: Down-ports begin** — first units translated to each of lisa_/mac_/tp_
  targets, proving the four-target flow. **Started 2026-12-06** with
  Bisect: tp_bisect (verified under FPC tp mode, 24/24), mac_bisect
  (verified under FPC macpas mode, 20/20), lisa_bisect source (no Lisa
  toolchain available; temp-check only — see NOTICE.md). Heap core
  followed the same pattern 2026-12-06: tp_heap/mac_heap verified
  34/34 each, lisa_heap source temp-checked (see NOTICE.md).
  StreamX followed 2026-12-06: tp_streamx/mac_streamx verified 17/17
  each, lisa_streamx source temp-checked (see NOTICE.md).
  FormatX subset followed: tp_formatx/mac_formatx verified 24/24
  each, lisa_formatx source temp-checked (see NOTICE.md).
  HashMap subset followed: tp_hashmap/mac_hashmap verified 36/36
  each, lisa_hashmap source temp-checked (see NOTICE.md).
  CollectionsX subset (deque/CounterS/ChainMap over the dialect
  hash maps) followed: tp_/mac_ verified 40/40 each, lisa_ source
  temp-checked (see NOTICE.md).
  BigNum subset followed: tp_/mac_ verified 28/28 each, lisa_ source
  temp-checked (see NOTICE.md).
  Fractions subset followed (after big divmod was added to the
  dialect BigNums): tp_/mac_ verified 37/37 each, lisa_ source
  temp-checked (see NOTICE.md).
  IterUtils subset followed: tp_/mac_ verified 22/22 each, lisa_
  source temp-checked (see NOTICE.md).
  Decimal subset followed (over the dialect BigNums): tp_/mac_
  verified 38/38 each, lisa_ source temp-checked (see NOTICE.md).
  MathX subset followed: tp_/mac_ verified 72/72 each, lisa_ source
  temp-checked (see NOTICE.md).
  Statistics subset followed (over tp_mathx/tp_bisect): tp_/mac_
  verified 38/38 each, lisa_ source temp-checked (see NOTICE.md).
  RandomX subset followed: tp_/mac_ verified 33/33 each, lisa_
  source temp-checked (see NOTICE.md).
  ArrayX subset followed: tp_/mac_ verified 50/50 each, lisa_
  source temp-checked (see NOTICE.md).
  NDArray subset followed: tp_/mac_ verified 50/50 each, lisa_
  source temp-checked (see NOTICE.md).
  TelnetX subset followed: tp_/mac_ verified 28/28 each, lisa_
  source temp-checked (see NOTICE.md).
  DateTimeX subset followed: tp_/mac_ verified 67/67 each, lisa_
  source temp-checked (see NOTICE.md).
  Tables subset followed: tp_/mac_ verified 61/61 each, lisa_
  source temp-checked (see NOTICE.md).
  Csv subset followed: tp_/mac_ verified 31/31 each, lisa_ source
  temp-checked (see NOTICE.md).
  MachineX subset followed: tp_/mac_ verified 53/53 each, lisa_
  source temp-checked (see NOTICE.md).
  NetX subset followed: tp_/mac_ verified 37/37 each, lisa_ source
  temp-checked (see NOTICE.md).
  FunctUtils subset followed: tp_/mac_ verified 38/38 each, lisa_
  source temp-checked (see NOTICE.md).
  HarnessX subset followed: tp_/mac_ verified 22/22 each, lisa_
  source temp-checked (see NOTICE.md).
  Json subset followed: tp_/mac_ verified 45/45 each, lisa_ source
  temp-checked (see NOTICE.md). At that point all 25 FPC units then
  existing had dialect versions in all three down-level targets.
  Struct subset followed: tp_/mac_ verified 40/40 each, lisa_ source
  temp-checked (see NOTICE.md). The 26th FPC unit (TextWrap, 2026-12-10)
  has its tp_/mac_/lisa_ down-ports (M11, 2026-12-10); Base64 (27th)
  FPC-only so far.
- **M10+ (endgame)** — NumPy/Pandas-class stack: Tables/DataFrame, columnar
  ops, group-by, aggregation; Mac–Pi Phase 2 harness protocol on top of
  TelnetX/StreamX. Tables core v0.1 done 2026-12-06 (see NOTICE.md):
  float64 columns, filter/sort/head/select, NaN-skipping reductions,
  group-by aggregation. **String columns and single-key inner/left joins
  added 2026-12-10** (see NOTICE.md); indexes/labels remain deferred.
  Mac-Pi Phase 2 harness protocol core (HarnessX session layer over
  NetX/TelnetX/StreamX) also done 2026-12-06 (see NOTICE.md), now
  tested over the NetXSockets TCP backend.
- **M11: Text/string utilities** — new stdlib port. **TextWrap done
  2026-12-10** (see NOTICE.md): TextWrapper wrap/fill with the full
  option set, Wrap/Fill/Shorten convenience functions and Dedent/Indent;
  the regex splitter is transliterated to ASCII scanners and validated
  differentially against CPython 3.12. tp_/mac_/lisa_ down-ports also
  done (bounded short-string subsets, error codes; 59/60/60 tests).
  Differential checks: 2,507 texts x 10 wrap configs (25,070) and 2,007
  shorten/dedent/indent cases per dialect, all identical to CPython 3.12.
  **Base64 done 2026-12-10** (27th FPC unit; see NOTICE.md): base64
  b64encode/b64decode (+altchars, validate, urlsafe, standard),
  base32 + base32hex + base16 encode/decode (casefold; map01), as a
  streaming transliteration of binascii a2b_base64 + base64.py helpers;
  a85/b85 + legacy uu/xx + file helpers are documented gaps. Verified
  differentially against CPython 3.12 (4,456 decode + 1,010 encode
  cases incl. lenient/strict/casefold/altchars/map01; 0 mismatches);
  105/105 tests, warning-free, also under -Cr -Co. No dialect
  down-ports (M9 backlog).

## Definition of done for a port

- [ ] Unit compiles warning-free in `{$mode objfpc}` + `{$H+}`
- [ ] Two layers respected: core portable, veneer/backend FPC-or-OS-only and logic-free
- [ ] Public API documented in header comments
- [ ] Known-answer tests pass, including edge cases (empty input, one element)
- [ ] Outputs cross-checked against CPython where feasible
- [ ] NOTICE.md entry added (attribution + change summary)
- [ ] PLAN.md queue updated
