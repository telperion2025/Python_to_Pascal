# Python_to_Pascal

Porting useful Python libraries to Free Pascal, so Pascal has increased functionality.

## Mission

Principally: **give Pascal a data-science-grade library stack.** The long-term
goal is a NumPy/Pandas-class stack in Pascal, built on the portable heart of
the Python standard library (and, where the stdlib runs out, our own
infrastructure units). Everything starts from the Python source: whatever
language CPython implements a module in — Python or C — we translate it into
Pascal as far as possible; documented behaviour fills the gaps.

## Doctrine (confirmed by Andrew, 2026-12-06)

- **Translate the source.** Track structure, names and control flow closely.
- **Docs fill the gaps.** Where a direct translation does not map cleanly
  (runtime magic, object model, machine-level tricks), the documented
  behaviour of the module is the authority.
- **Four dialect targets.** Every ported unit exists in up to four versions:
  - `fpc/` — modern Free Pascal (`{$mode objfpc}`, `{$H+}`), unit names
    unprefixed (`Statistics`). This is the reference implementation.
  - `lisa_pascal/` — Lisa/Clascal-era Pascal, units prefixed `lisa_`
    (`lisa_statistics`).
  - `mac_pascal/` — Macintosh THINK Pascal class dialects, units prefixed
    `mac_` (`mac_statistics`).
  - `turbo_pascal/` — Turbo Pascal-era dialect, units prefixed `tp_`
    (`tp_statistics`).
  The FPC version is ported first; the other targets are down-ports of its
  portable core (see [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)).
- **Portable core + modern veneer.** The FPC unit is written in two layers:
  a portable core (plain Pascal, no generics/RTTI) that the down-level ports
  translate, and a thin FPC-only veneer (generics, for-in) discarded on the
  down-level targets.
- **Pure portable code.** No OS-specific units in data-plane logic.
- **Every unit ships with tests.** Known-answer cases, cross-checked against
  real CPython output where feasible.

## Licensing

CPython and the standard library are PSF-2.0 licensed. Because units here are
translated from CPython source (Python or C), they are derivative works: each
unit carries a header note naming its Python module, and the required PSF
notice plus a change summary live in [NOTICE.md](NOTICE.md).

## Repository layout

```
README.md            this file
NOTICE.md            PSF-2.0 attribution + change summary per translated unit
docs/
  PLAN.md            roadmap, porting queue, status
  ARCHITECTURE.md    layers, targets, prefixes
  STYLE.md           Pascal style guide for this project
  PORTING.md         how to port a Python module, step by step
units/
  fpc/               reference implementations, unprefixed unit names
  lisa_pascal/       lisa_-prefixed down-ports
  mac_pascal/        mac_-prefixed down-ports
  turbo_pascal/      tp_-prefixed down-ports
  _template/         copy to start a new port
src/                 helper programs (e.g. golden-output generators)
tests/               shared test harness
```

## Building

Requires Free Pascal (fpc >= 3.0) for the reference units:

```sh
cd units/fpc/<name>
fpc <name>.pas        # compile the unit
fpc test_<name>.pas   # build and run the tests
```

## Current status

See [docs/PLAN.md](docs/PLAN.md).

## License

MIT.
