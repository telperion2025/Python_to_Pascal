# Python_to_Pascal

Porting useful Python libraries to Free Pascal, so Pascal has increased functionality.

## Mission

Python's standard library is a treasure chest of battle-tested, well-documented
functionality. Pascal's is comparatively thin. This project ports that treasure
chest into modern Free Pascal units, so Pascal has increased functionality.

Doctrine (confirmed by Andrew, 2026-12-06):

- **Translate the source.** Whatever language CPython implements a module in —
  Python or C — we translate that source into Pascal as far as possible,
  tracking structure, names and control flow closely.
- **Docs fill the gaps.** Where a direct translation does not map cleanly
  (runtime magic, object model, machine-level tricks), the documented behaviour
  of the module is the authority for filling the gap.
- **Target: modern Free Pascal** (`{$mode objfpc}`, `{$H+}`), pure portable code,
  no OS-specific units.
- **Every unit ships with tests.** Known-answer cases, ideally cross-checked against
  real CPython output.
- **Down-level doctrine.** Where a modern-only feature is unavoidable (generics,
  exceptions), isolate it behind the smallest possible surface so the same source
  is a plausible starting point for later down-level dialect targets (Turbo-era,
  Lisa-era).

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
  STYLE.md           Pascal style guide for this project
  PORTING.md         how to port a Python module, step by step
units/               one directory per ported module
  _template/         copy this to start a new port
src/                 any helper programs (e.g. golden-output generators)
tests/               shared test harness
```

## Building

Requires Free Pascal (fpc >= 3.0). Each unit lives in `units/<name>/` with a
`<name>.pas` and a `test_<name>.pas`:

```sh
cd units/<name>
fpc <name>.pas        # compile the unit
fpc test_<name>.pas   # build and run the tests
```

## Current status

See [docs/PLAN.md](docs/PLAN.md).

## License

MIT.
