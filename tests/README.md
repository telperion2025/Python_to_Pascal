# Tests

Each unit carries its own `test_<name>.pas` console runner next to the unit
(see `units/_template/`). Build and run:

```sh
cd units/fpc/<name>
fpc <name>.pas && fpc test_<name>.pas && ./test_<name>
```

Planned (M3): a golden-test harness in `src/` that runs Python 3 to generate
known-answer files, then diffs Pascal output against them. Scripts land here
when that milestone starts.
