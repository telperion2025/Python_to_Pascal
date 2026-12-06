# Python_to_Pascal

Porting useful Python libraries to Free Pascal, so Pascal has increased functionality.

## Mission

Python's standard library is a treasure chest of battle-tested, well-documented
functionality. Pascal's is comparatively thin. This project ports the portable
heart of that treasure chest into modern Free Pascal units, written idiomatically
in Pascal rather than transliterated line-by-line from Python.

Doctrine:

- **Port the functionality, not the syntax.** A Python generator expression does not
  become a pointer-to-callback abomination; it becomes a Pascal iterator record or a
  plain loop. The goal is Pascal that a Pascal programmer would have written.
- **Portable core only.** Everything targets pure FPC (`{$mode objfpc}`, no OS-specific
  calls) so units can also serve as candidate source for down-level dialect targets
  (Turbo-era, Lisa-era) later.
- **From scratch per house conventions.** We write our own implementations against the
  documented behaviour of the Python standard library. Python source is consulted as
  *specification*, not copied; CPython implementations are MIT/PSF-licensed but we
  treat the observable behaviour, not the code, as the thing being ported.
- **Every unit ships with tests.** A port that is not tested against known-answer cases
  (including CPython outputs where practical) is not done.

## Repository layout

```
README.md            this file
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
