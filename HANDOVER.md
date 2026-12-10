# Handover — for the next programmer

Welcome. This file is the operational handover for the Python_to_Pascal
project: what state the repo is in, how to build and test everything,
the traps that will bite you (several already bit us, repeatedly), and
what work remains. Read `AGENTS.md` first — it is the working contract
(it overrides anything here if they conflict) — then `docs/PLAN.md`,
`docs/ARCHITECTURE.md`, `docs/PORTING.md`, `docs/STYLE.md`.

## 1. What this project is

Ports of Python standard-library functionality to Pascal, plus own
infrastructure units, in **four dialect targets**:

| Folder | Dialect | Prefix | How verified here |
|---|---|---|---|
| `units/fpc/` | Modern Free Pascal (reference) | none | Native FPC 3.2.2, full test suites |
| `units/turbo_pascal/` | Turbo Pascal subset | `tp_` | FPC in `{$mode tp}` |
| `units/mac_pascal/` | Macintosh Pascal subset | `mac_` | FPC in `{$mode macpas}` |
| `units/lisa_pascal/` | Lisa/Clascal-era subset | `lisa_` | **Not compiled with a real Lisa toolchain** (see §7) |

Doctrine (from `docs/PLAN.md`): port in full even where FPC duplicates
functionality — the FPC unit is the reference the other three targets
down-port from. Portable core only in data-plane code; OS-specific
units live behind backend seams (see ARCHITECTURE.md).

**Licensing (two layers):** original project code/docs are MIT
(`LICENSE`). Units translated from CPython source are PSF-2.0
(`LICENSE-PSF.txt`); every translated unit's header names its Python
module and `NOTICE.md` carries the per-unit attribution + change
summary PSF-2.0 requires. **Update NOTICE.md for every unit you touch.**

## 2. Current state (as of commit `10b640e` + deepening commits)

All **25 FPC units** exist and pass, and **all 25 now have tp/mac/lisa
versions**:

- FPC reference: **27 units, all suites green** (re-measure with
  `.github/scripts/run_all_suites.sh`; do not trust a count in this
  file). Recent additions: NetX 46 (real TCP backend), HarnessX 28
  (session over TCP), Tables 76 (string columns + joins), TextWrap 53
  (new port, decoded from CPython 3.12), Base64 105 (b64/b32/b32hex/
  b16; differential-tested vs CPython 3.12; no dialect down-ports).
- Turbo Pascal: 26 units, all green (FPC `tp` mode); TextWrap 59.
- Macintosh Pascal: 26 units, all green (FPC `macpas` mode); TextWrap 60.
- Lisa: 27 units, all green when built directly under FPC's default
  mode; the sources also pass the Clascal-era lint. **No real Clascal
  compiler has ever seen them.** (The 27th Lisa file is `lisa_textwrap`,
  translated from `mac_textwrap`; the 26th was `lisa_serial`.)

Dialect versions are **subsets**: bounded buffers (256 elements,
≤4096-byte streams, short strings, ≤3 NDArray dims), error codes
instead of exceptions, kind enums instead of function pointers in TP
mode. Every subset deviation is documented in the unit header — read
the header before extending a unit.

Milestones: M0–M8 cores done, M9 (down-ports) reached full unit
coverage, M10 started (Tables + HarnessX cores). See `docs/PLAN.md`
for the queue and historical notes.

## 3. Building and testing

FPC 3.2.2 is installed admin-free on this Mac: payload in `~/fpc`,
`~/.local/bin/fpc` on PATH, `~/.fpc.cfg -> ~/fpc/etc/fpc.cfg`.
**If a system FPC is ever installed, delete the `~/.fpc.cfg` symlink
first** or the relocated config will shadow it.

Pre-push sweep (same checks as CI, all four targets + lint):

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

## 6. How to add / deepen a unit

1. Read `docs/PORTING.md` + the FPC exemplar (`units/fpc/Statistics/`).
2. Fetch the CPython 3.12 source for the module; translate structure
   and names as closely as the language allows. Document every
   deviation in the unit header **and** `NOTICE.md`.
3. Write `units/fpc/<Name>/<Name>.pas` + `test_<Name>.pas` with
   known-answer tests (empty input, one element, boundary indexes).
   Golden values from real Python runs (see §4).
4. Build/run normal **and** `-Cr -Co`; fix the unit, never weaken a
   test to make it pass (one exception allowed by history: tests that
   encoded a wrong expectation about the *unit's own documented
   semantics* got corrected with a comment — e.g. TelnetX 3-byte
   negotiation replies).
5. Down-port pattern that works: bounded record buffers, error-code
   var instead of exceptions, kind enums instead of function
   pointers (TP), named fixed array/string types for parameters.
   Generate mac from tp by prefix rename (`tp_`→`mac_`, mode line,
   header wording), verify under `macpas`; generate lisa from mac the
   same way, then temp-check lisa under objfpc in a scratch dir
   (adapt only procedural-pass syntax in the *test copy* if needed,
   e.g. `@KeyAbs` — unit sources themselves need no adaptation).
6. Update `NOTICE.md` (one row per unit per dialect) and
   `docs/PLAN.md` (milestone status lines).
7. Commit per unit (subject + separate `-m` body), then
   `git push origin main`. Direct pushes to `main` are the established
   workflow here (Andrew authorized this; AGENTS.md's "stop for review"
   is superseded by that authorization — but do not squash/rebase
   pushed history).

## 7. What remains

- **Lisa verification**: compile all 26 `lisa_*` units with a real
  Clascal/Lisa toolchain and fix dialect discrepancies (objects,
  string limits, pointer syntax are the likely friction points).
  Expect a debugging pass; the sources were generated from the mac
  versions by rename + checks under FPC default mode only. CI now runs
  those tests directly, which catches ordinary syntax/logic rot but
  still proves nothing about a genuine Lisa compiler.
- **Deepen dialect subsets**: bounds (256 elems, short strings),
  tp_decimal ln/exp/power, tp_mathx remaining functions, tp_ndarray
  slicing/views, tp_iterutils tee, tp_csv Sniffer/DictReader,
  tp_collections defaultdict.
- **FPC documented gaps**: DecimalX transcendentals, FunctUtils
  `cached_property`/`singledispatch`/`total_ordering`, CollectionsX
  namedtuple/User* wrappers, DateTimeX tz database.
- **Real backends**: NetX/MachineX/HarnessX are loopback/simulated
  cores with documented seams. Writing FPC Sockets / MacTCP /
  Lisa-serial transports and GPIO backends is the Mac–Pi Phase 2 work.
- **Veneer layer** (ARCHITECTURE.md): the FPC units are core-only so
  far (Statistics v0.1 shape); generic veneers were deferred until a
  unit needs them.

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
