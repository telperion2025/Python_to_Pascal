# Python_to_Pascal

Porting useful Python libraries to Free Pascal, so Pascal has increased functionality.

## Mission

**Revive Pascal as a serious, capable language.** Principally, port as much
Python standard-library functionality as practical to **modern Free Pascal
(FPC)**, and provide idiomatic Pascal conveniences and measured speed wins.
An additional long-term direction is a NumPy/Pandas-class data-science stack,
built on a faithful portable heart plus own infrastructure. Pascal speed
advantages are workload-dependent, not a claim that Pascal beats Python,
NumPy, C extensions, or specialized libraries in every case.

Everything starts from the Python source where a CPython module exists:
whatever language CPython implements a module in — Python or C — translate it
into Pascal as far as possible; documented behaviour fills gaps. Original
Pascal-ergonomic APIs are allowed when documented as additions, not disguised
as CPython compatibility.

## Doctrine (FPC-first; updated 2026-12-10)

- **FPC reference first.** `units/fpc/` modern Free Pascal (`{$mode objfpc}`,
  `{$H+}`) is the primary target; unit names are unprefixed. FPC work is not
  blocked on other dialects. FPC-only veneers may use generics, classes,
  exceptions, overloads, Unicode/AnsiString, and convenience wrappers; any
  veneer is logic-free over a faithful core when intended for down-porting.
- **Translate the source.** Track structure, names and control flow closely;
  rename snake_case→PascalCase where documented; document every deviation in
  unit header + `NOTICE.md`. Port in full, even where FPC duplicates
  functionality, unless scope explicitly says otherwise; don't trim because
  FPC already has something.
- **Books.** [docs/BOOKS.md](docs/BOOKS.md) says which units take the place
  of each chapter of six Python books.
- **FPC coverage inventory.** See [docs/FPC-COVERAGE.md](docs/FPC-COVERAGE.md)
  for CPython 3.12 stdlib vs FPC / FPC-RTL / repo classifications:
  `full`, `subset`, `missing`, `RTL already`, `needs backend`, `out of scope`.
  Each repo port also carries a maturity label — `solid`, `usable` or
  `experimental` — saying how far a caller can rely on it today.
  Regenerate `python3 src/fpc_coverage.py`. Breadth + useful coverage take
  priority over finishing dialect down-ports.
- **Portable core + ergonomic veneer.** Faithful CPython-derived portable
  core; FPC-only idiomatic layer on top. Portable-core restrictions for old
  dialects apply on the downports branch, not to FPC-only APIs.
- **Success measures.**
  - *FPC mainline:* CPython modules translated, tested against real CPython
    3.12 output, documented, gap-listed; ergonomic FPC API; measured
    runtime/memory/startup/build speed; correctness under `-Cr -Co`.
  - *Downports branch:* `tp_`/`mac_`/`lisa_` coverage + explicit dialect
    verification + bounded-subset documentation.
- **Pure portable code in data plane.** No OS-specific units in core; real
  transports, filesystem/process/hardware, SQLite, etc. sit behind backend
  seams. Networking uses declared transport interfaces.
- **Every FPC unit ships known-answer tests**, empty/singleton/boundary
  cases, cross-checks against CPython 3.12 where feasible; no weakened tests.
- **Performance claims are measured.** Reproducible benchmarks state baseline
  (CPython pure Python, NumPy/Pandas, other Pascal libraries where relevant),
  hardware, build mode, workload, timing, memory; no blanket speed claims.

### Downports (separate development branch)

Historical four-target support lives on the **`downports` branch** (removed
from `main` 2026-12-10) and is **not a per-unit FPC gate**. FPC unit creation
does not require `lisa_`, `mac_`, `tp_` versions; NOTICE dialect rows are
added only when those versions are added (on that branch).

On the downports branch:
- `lisa_` Lisa/Clascal-era; `mac_` THINK Pascal class; `tp_` Turbo Pascal;
- `mac_` from `tp_` rename + mode/header rename; `lisa_` from `mac_` rename,
  temp-check + Lisa subset lint, on-going real Lisa verification;
- portable core only; bounded short strings, fixed arrays, error codes,
  kind enums instead of function pointers in TP, no RTTI/generics;
- run full existing suites + `python3 src/lisa_lint.py units/lisa_pascal`.

## Licensing

Two layers — read this before redistributing any unit:

- **This project's original code and documentation: MIT** (`LICENSE`).
- **Units translated from CPython source: PSF-2.0.** CPython and the
  standard library are PSF-2.0 licensed, and translated units are
  derivative works of them; the project's MIT license does not (and
  cannot) relicense those files. Each translated unit's header names its
  Python module, the full PSF-2.0 text is in
  [`LICENSE-PSF.txt`](LICENSE-PSF.txt), and the per-unit change summaries
  required by PSF-2.0 live in [NOTICE.md](NOTICE.md).

## Repository layout

```
README.md            this file
HANDOVER.md          handover notes for the next programmer (state, traps, workflow)
LICENSE              MIT license (this project's original code/docs)
LICENSE-PSF.txt      PSF-2.0 license text (CPython-derived units)
NOTICE.md            PSF-2.0 attribution + change summary per translated unit
docs/
  PLAN.md            roadmap, porting queue, status
  FPC-COVERAGE.md    generated CPython 3.12 stdlib vs FPC inventory
  ARCHITECTURE.md    layers, targets, prefixes
  STYLE.md           Pascal style guide for this project
  PORTING.md         how to port a Python module, step by step
units/
  fpc/               FPC-first reference implementations, unprefixed
  _template/         copy to start a new port
  (lisa_pascal/ mac_pascal/ turbo_pascal/ live on the `downports` branch)
src/                 helper programs (goldens, coverage, ...)
tests/               shared test harness
examples/            runnable demos (see examples/README.md)
Makefile.fpc         generated fpcmake package (src/gen_package_files.py)
PythonToPascal.lpk   generated Lazarus package (same generator)
```

## Building

Requires Free Pascal (fpc >= 3.0) for the reference units:

```sh
cd units/fpc/<name>
fpc <name>.pas        # compile the unit
fpc test_<name>.pas   # build and run the tests
./test_<name>
```

Units may depend on sibling units (e.g. `Statistics` uses `Bisect` in its
implementation): build the dependency first, then add `-Fu../<Dep>` to the
`fpc` commands for the dependent unit.

FPC 3.2.2 is installed natively on this Mac (2026-12-06): the official
universal dmg payload extracted to `~/fpc` (no/admin-free), tools symlinked
into `~/.local/bin` (on PATH), and `~/.fpc.cfg -> ~/fpc/etc/fpc.cfg`
(generated by `samplecfg` for that prefix). Docker (`debian:bookworm-slim`
+ `apt fpc`) also works as a fallback build route.

### Running the whole suite (and testing on macOS)

CI tests on Linux (x64 and arm64) and Windows. macOS is tested locally:

```sh
sh src/provision_onnxruntime.sh                  # ONNX Runtime for this platform (SHA-256 pinned)
sh src/build_micropython.sh                      # MicroPython for MicroPyEngine (needs gcc or clang)
sh .github/scripts/run_fpc_suite.sh units/fpc     # every unit; ends with "FAIL flag = 0"
FPC_DEP_FLAGS="-Fu../../fpc/*/" sh .github/scripts/run_fpc_suite.sh units/extras
sh examples/run_examples.sh
```

For the checked build add `FPC_EXTRA_FLAGS="-Cr -Co -Sew"` in front of the suite
commands. On Apple silicon, see `docs/STYLE.md` ("AArch64: managed-record
temporaries") before chasing an odd crash.

### Packaging

`Makefile.fpc` builds every unit as one fpcmake package:

```sh
FPCDIR=<fpc lib dir> fpcmake && make
```

`PythonToPascal.lpk` is the matching Lazarus package (all units in
`units/fpc/` and `units/extras/`). Regenerate both after adding units
with `python3 src/gen_package_files.py`. Runnable demos are in
`examples/` (`sh examples/run_examples.sh`).

## Current status

See [docs/PLAN.md](docs/PLAN.md).

## License

MIT for original code and documentation (`LICENSE`); PSF-2.0 for units
derived from CPython source (`LICENSE-PSF.txt` — see
[Licensing](#licensing) and [NOTICE.md](NOTICE.md)).
