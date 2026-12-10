# Handover — for the next programmer

Welcome. This file is the operational handover for the Python_to_Pascal
project: what state the repo is in, how to build and test everything,
the traps that will bite you (several already bit us, repeatedly), and
what work remains. Read `AGENTS.md` first — it is the working contract
(it overrides anything here if they conflict) — then `docs/PLAN.md`,
`docs/ARCHITECTURE.md`, `docs/PORTING.md`, `docs/STYLE.md`.

## 1. What this project is

**FPC-first** ports of Python standard-library functionality to Pascal,
plus own infrastructure units. Goal: revive Pascal as a serious capable
language; port as much Python stdlib as practical; faithful CPython cores +
idiomatic FPC-ergonomic veneers; honest gaps; measured speed. Additional
data-science direction: NumPy/Pandas-class stack. FPC reference is primary;
FPC work isn't blocked on other dialects.

### FPC verification

| Folder | Dialect | Prefix | How verified here |
|---|---|---|---|
| `units/fpc/` | Modern Free Pascal (reference) | none | Native FPC 3.2.2, full test suites, checked `-Cr -Co`, CPython-3.12 differential where feasible |

### Downports — separate development branch

A `downports` branch (pushed 2026-12-10 at `8116bd0`) preserves the dialect
sources; the directories still also live on `main` pending an explicit
removal decision — do not delete them from main without updating CI/docs.
In this checkout, historical downports exist and are tested, but are **not
per-unit FPC requirements**. On the downports branch:

| Folder | Dialect | Prefix | How verified here |
|---|---|---|---|
| `units/turbo_pascal/` | Turbo Pascal subset | `tp_` | FPC in `{$mode tp}` |
| `units/mac_pascal/` | Macintosh Pascal subset | `mac_` | FPC in `{$mode macpas}` |
| `units/lisa_pascal/` | Lisa/Clascal-era subset | `lisa_` | **Not compiled with a real Lisa toolchain** (see §7); FPC-emulated tests + Lisa lint |

Conditional downport discipline: bounded buffers/short strings, error
codes instead of exceptions, kind enums instead of function pointers in TP,
no RTTI/generics in core, portable core only; per-dialect NOTICE/PLAN.
FPC-only veneers aren't shared into downports. Don't let these restrictions
drive FPC-only APIs. Dialect details + deviations live in unit headers.

**Licensing (two layers):** original project code/docs are MIT (`LICENSE`).
CPython-derived units are PSF-2.0 (`LICENSE-PSF.txt`); unit headers name
Python modules; `NOTICE.md` carries per-unit attribution + change summary +
documented deviations + Pascal-ergonomic additions. **Update NOTICE.md for
every unit touched; per-dialect rows only when dialect versions added.**
FPC-only units need no `lisa_`/`mac_`/`tp_` rows. Original Pascal units
need no invented CPython attribution.

## 2. Current state

Re-measure with `.github/scripts/run_all_suites.sh`; don't trust counts in
this file; `NOTICE.md` authoritative per-unit status + `docs/PLAN.md`
queue. `docs/FPC-COVERAGE.md` generated FPC stdlib inventory; regenerate
`python3 src/fpc_coverage.py`.

### FPC reference

**28 ported units + PyTypes infrastructure (29 test runners), all suites
green.** FPC-only additions in current work:
**Base64** (27th) b64/b32/b32hex/b16 differential-tested vs CPython 3.12.
**ArgParse** (28th FPC unit; CPython argparse core + FPC adaptations; no dialects);
**PyTypes** shared canonical array types aliased by 19 units.
Other recent additions include **TextWrap** (26th; CPython 3.12-oriented),
NetX real TCP transport + transport seam, `NetXSockets`, HarnessX real
loopback testing, Tables string columns + joins. Unit-specific counts +
details in NOTICE; recent full sweep currently includes existing downports.

### Downports (currently committed; separate branch work)

- **Turbo Pascal:** 26 units green in FPC `tp`; conditional subsets.
- **Macintosh Pascal:** 26 units green in FPC `macpas`.
- **Lisa:** 27 FPC-emulated tests + lint in checkout; **no real Clascal
  compiler has ever seen Lisa sources.** No claim of real Lisa verification.
- FPC Base64 (27th) + ArgParse (28th) not currently downported;
  FPC TextWrap has downports.

Milestones: M0–M8 FPC/downport history; M9 historical downport coverage;
M10 Tables/HarnessX; M11 TextWrap/Base64/FPC coverage work. FPC-first
coverage + ergonomic FPC veneer + measured speed are current emphasis;
downport expansion tracked separately. See `docs/PLAN.md`.

## 3. Building and testing

FPC 3.2.2 is installed admin-free on this Mac: payload in `~/fpc`,
`~/.local/bin/fpc` on PATH, `~/.fpc.cfg -> ~/fpc/etc/fpc.cfg`.
**If a system FPC is ever installed, delete the `~/.fpc.cfg` symlink
first** or the relocated config will shadow it.

Pre-push sweep (FPC-first; also checks existing downports in checkout + lint;
CI additionally runs the FPC suite checked with `-Cr -Co -Sew` — warnings fail):

```sh
sh .github/scripts/run_all_suites.sh
```

Per unit (from the unit's directory):

```sh
fpc <Name>.pas && fpc test_<Name>.pas && ./test_<Name>   # exits 1 on failure
```

Sibling dependencies need `-Fu`: e.g. Statistics uses
`-Fu../Bisect -Fu../MathX -Fu../RandomX`; Tables uses
`-Fu../HashMap -Fu../NDArray`; NetX/HarnessX similarly
(`-Fu../StreamX -Fu../NetX -Fu../TelnetX`). Grep the unit header or
its `uses` clauses for the exact list. A robust way to sweep
everything: parse each unit/test `uses` clause, add `-Fu` per sibling
unit found, compile unit then test in its own directory, run, and
clean `*.o *.ppu` plus the test **executable by exact name**.

Dialect units build the same way in their directories
(`fpc test_tp_bisect.pas` etc. — the `{$mode}` directive is in the
unit). The Lisa tests build under FPC's default mode with no prepended
directive (the procedural-pass arguments are written `@KeyAbs` in the
tests); this is now CI-gated. Units with dialect dependencies (tp_tables → tp_ndarray +
tp_mathx, tp_harnessx → tp_netx + tp_telnetx + tp_streamx, …) need
those compiled first in the same directory (FPC finds sibling
units in the current directory by default when compiling from there;
test programs may need the dependency `.ppu`s present).

**Clean-up warning:** compiled artifacts (`*.o`, `*.ppu`, test
executables) are gitignored via `test_*` + `!test_*.pas`, but be
careful with shell globs: `rm -f test_*` **deletes the test sources**.
Always remove exact executable names.

Checked builds used during development:
`fpc -Cr -Co <unit>.pas` + test — new units were verified this way.

## 4. Golden values — rules that matter

- Goldens must come from **real interpreter output**. Run Python
  (`python3`, locally 3.14 + NumPy 2.5.4) or NumPy and paste values;
  never invent expected numbers.
- CPython source is pinned to the **3.12 branch, SHA `40533a4`** for
  algorithms/messages/coefficients. Local Python is 3.14 and differs
  in places (notably `NormalDist.samples` switched to inverse-CDF,
  `geometric_mean` zero handling, `math.fma` presence). Where they
  differ, **3.12 semantics win**.
- Download CPython 3.12 sources from GitHub raw
  (`raw.githubusercontent.com/python/cpython/3.12/...`) as needed;
  earlier scratch downloads under `/private/var/folders/.../opencode/`
  are session temp and may not persist.
- First-person identity/source statements in input text are quoted
  faithfully as source content, never adopted as provenance.

## 5. Traps (learned the hard way — please add yours here)

### Pascal/FPC traps
- **Unit header comments**: `{` blocks must close with `}` on the last
  bullet line before `{$mode}` or the whole file is commented out.
  This bit us repeatedly; the template warns about it too.
- **Type name = unit name collisions** are fatal in FPC's
  case-insensitive namespace: `tp_decimal` unit vs `tp_Decimal` type,
  `tp_ndarray` vs `tp_NDArray`, `tp_bignum` vs `tp_BigNum`. Suffix
  types differently (`tp_DecVal`, `tp_NdVal`, `tp_BigVal`).
- **Ordered comparisons with NaN raise `EInvalidOp`** in objfpc mode
  (and TP mode traps FP errors as runtime error 207). Test NaN by bit
  pattern (`Move` to a LongWord pair/record), never `V <> V` in
  objfpc units; in TP units `V <> V` also traps in arithmetic.
- **TP mode (`{$mode tp}`) realities**, all hit during M9:
  - `Integer` is 16-bit — ordinals/microseconds need `LongInt`
  - No classes/exceptions, no dynamic arrays, no open-array params
    in most positions (often needs a named fixed-array type), and
    `$V+` strictness: `var` string params must match declared string
    type exactly (use a named `string[63]` type, not inline
    `string[63]` in a parameter list)
  - A function name **cannot be read as its own result variable**
    inside its body (`if not FindSlot then`, `Inc(FuncName)`,
    `FuncName := FuncName + X` all fail) — use a local result var
  - `if not Func(args) then` can fail to parse — assign to a Boolean
    temp first
  - Empty `then ;` branches are syntax errors — use `begin end`
  - No `Tan` builtin (use Sin/Cos); procedural-type calls fail, hence
    dropped `key=` in tp_bisect and op/pred **kind enums** elsewhere
  - `LongWord * Real` arithmetic truncates to 48-bit TP Real —
    force Double variables for intermediates (tp_randomx bit us)
- **`Int64(Double)` is a bit-cast, not a conversion** — use `Trunc`.
  `UInt32 * Double` constant expressions evaluate in Single — force
  Double temporaries. `UInt32*UInt32` promotes and can fail `-Cr` —
  use UInt64 intermediates.
- **FP overflow/invalid arithmetic raises** in objfpc mode
  (`Inf + -Inf`, overflow adds). Track specials as flags or catch
  `EOverflow`; Extended→Double saturates to finite MaxDouble, so
  pre-check exp/sinh argument ranges.
- **Intentional UInt64 wraparound** needs scoped
  `{$OVERFLOWCHECKS OFF}` (`{$O-}` alone is ineffective).
- FPC zero-initializes `out` params: aliased calls like
  `BigFloorDivMod(Den, …, Den, …)` can zero their own input — use a
  temp variable.
- `Move` of a Double into a record for bit tests is the portable
  NaN/inf/ulp mechanism used across MathX/RandomX-downports.
- **`Packed` is a reserved word** — cannot name a variable that.
- Double-quoted strings are rejected in objfpc mode.

### Workflow traps
- When splicing files with Python by searching for a function header,
  anchor the search **after the `implementation` marker** — the
  interface declaration matches first and will clobber the interface
  (this corrupted two files mid-session; both were rewritten).
- Python triple-quoted patch scripts break on Pascal code containing
  `''''` (single-quote char literals). Write fragments to files with
  the file tool and splice by reading them.
- Commit messages: pass subject and body as **separate `-m` flags**.
  One early commit (`5d23a3b`) has literal `\n` text in its body.

## 6. How to add / deepen an FPC unit

1. Read `docs/PORTING.md` + FPC exemplar (`units/fpc/Statistics/`); check
   `docs/FPC-COVERAGE.md`, FPC RTL/FCL, NOTICE + PLAN.
2. Fetch CPython 3.12 source; translate structure + names as closely as
   Pascal allows. Document every CPython deviation + Pascal-ergonomic
   addition in unit header **and** `NOTICE.md`.
3. Write `units/fpc/<Name>/<Name>.pas` + `test_<Name>.pas`; known-answer
   tests incl. empty, one element, boundary, invalid, round trip. Golden
   values from real CPython 3.12 runs (see §4); don't invent.
4. Build/run normal + `-Cr -Co`; FPC suite; full shared sweep when shared
   code/docs or existing downports are touched. Never weaken tests. Correct
   only a test proven to encode wrong expectation, with comment; fix unit
   otherwise. Performance claims require reproducible benchmark + baseline.
5. Update `NOTICE.md` attribution + change summary + gaps; `docs/PLAN.md`
   status/queue; `docs/FPC-COVERAGE.md` (`python3 src/fpc_coverage.py`;
   review diff); HANDOVER if operational. FPC-only work needs no per-
   dialect NOTICE rows.
6. Commit per unit with separate `-m` subject/body; push requested branch.
   Direct pushes to `main` authorized for this checkout (Andrew,
   2026-12-06); don't squash/rebase pushed history. CI remains gate.

### Conditional: downports branch

- FPC port + FPC tests first; shared FPC portable core, not FPC veneer.
- `tp_`, generated `mac_`, generated `lisa_` variants; per-dialect NOTICE
  + PLAN; bounded short-string/fixed-array subsets; error codes; kind enums
  in TP; no RTTI/generics in core; document omissions.
- Checked FPC `tp` + `macpas`; Lisa FPC-emulated test + `src/lisa_lint`;
  real Lisa verification separate. Generated starting points aren't parity.
- `mac_` from `tp_` rename + mode/header; `lisa_` from `mac_` rename;
  adapt test copies only where procedural syntax requires, unit sources
  need no adaptation per historical checks.
- Run full existing suites incl. Lisa lint; don't add downports for FPC-
  only units unless explicitly chosen.

## 7. What remains

### FPC-first work

- **Broaden CPython coverage.** Use `docs/FPC-COVERAGE.md`; prioritize
  `missing` + `subset`, broadly useful, correctly testable modules; verify
  `RTL already` + `full`. Original Pascal-ergonomic APIs + tests + docs;
  no requirement to add tp/mac/lisa variants.
- **Ergonomic FPC veneer.** Add idiomatic generic/container/string/
  exception/result conveniences + application-level templates; no logic in
  veneer; don't dilute faithful portable cores. FPC units aren't merely
  core-only in perpetuity; some are core-only valid.
- **Measured speed.** Committed benchmarks + reproducible baselines; don't
  claim blanket Pascal > Python/NumPy. Deepen hot paths only with tests +
  correctness checks.
- **FPC documented gaps**, currently per unit; examples: Base64 a85/b85 +
  legacy + files; DecimalX transcendentals; FunctUtils `cached_property` /
  `singledispatch` / `total_ordering`; CollectionsX namedtuple/User*;
  DateTimeX tz database; TextWrap Unicode; Json documented options; scope
  status in NOTICE not this rollup.
- **Real backends:** portable cores + backend seams; NetXSockets already
  provides FPC TCP/IPv4; MachineX + HarnessX status per NOTICE. Remaining Mac–Pi Phase 2: MacTCP/Lisa-serial target
  transports, real GPIO, Lisa serial wiring, target harness verification;
  other OS/process/filesystem/database backends as selected. NetX/MachineX/
  HarnessX don't claim production-complete real hardware.
- **Lisa lint/CI** remains verification hygiene, not FPC unit gate.

### Downports branch (not FPC blockers)

- Real Lisa verification; **27 `lisa_*` units**; fix Lisa subset issues;
  real Turbo Pascal + Macintosh Pascal verification when toolchain available.
- Deepen dialect subsets only on branch; track current actual items from
  unit headers rather than stale rollup.
- Don't use downport backlog to slow FPC stdlib coverage.

## 8. Quick orientation map

- `units/fpc/Statistics/` — the exemplar all FPC units follow
- `units/fpc/MathX/`, `RandomX/`, `BigNum/`, `HashMap/` — foundations
  most units depend on (check `uses` clauses before building)
- `units/_template/NewUnit.pas` — skeleton (note its header warning)
- `src/golddump.py` + `src/goldens/` — golden-dump harness (partial
  namespace coverage; tests mostly embed goldens directly)
- `NOTICE.md` — authoritative per-unit status; **trust it over this
  file's summary if they diverge**
- `docs/PLAN.md` bottom — milestone definitions and the definition
  of done checklist every port must meet
