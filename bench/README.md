# Benchmarks

Reproducible comparisons behind the project's speed claims. Each pair
(`bench_X.pas` / `bench_X.py`) does the same work on the same
deterministic data and prints a checksum so outputs can be cross-checked.

Run everything:

```sh
sh bench/run_benches.sh        # builds FPC with -O3, runs both sides
```

Python side uses `/opt/local/bin/python3.12` when present (falls back to
`python3`). FPC side is FPC 3.2.2, `-O3`, no range/overflow checks.

**Caveats.** Timings are averages over repeated reps on one machine
(the numbers below are from the development Mac, 2026-12-10, FPC 3.2.2 /
CPython 3.12). They are indicative, not universal: CPython C loops
(`json`, `csv`, `sorted`) are hard to beat from Pascal, NumPy vectorizes
where our NDArray unit loops in Pascal, and Python's `statistics` module
uses exact Fraction arithmetic (slower, more accurate) where our unit
uses doubles. "Pascal is faster" is workload-dependent — these benches
exist to keep claims honest and to catch regressions (e.g. the Json
builder and Statistics insertion-sort fixes below were found this way).

## Results (2026-12-10, development Mac)

| Bench | Work | FPC (avg ms) | Python (avg ms) | Notes |
| --- | --- | ---: | ---: | --- |
| json | dumps 5,000 objects, compact (362,040 chars) | 27.1 | 5.0 (`json` C encoder) | identical output length |
| csv | parse+format 50,001 rows × 4 cols | 162.1 | 106.4 (`csv` C module) | identical output + checksum |
| sort | sort 1M LCG ints | 69.8 | 259.4 (`sorted`, Timsort) | FPC side is in-bench quicksort (no sort unit yet); checksums equal |
| statistics | mean+median+stdev, 200k doubles | 58.9 | 234.6 (`statistics`, exact) | identical results to 4 dp. Caught+fixed our O(n²) insertion sort: 6,888 ms → 59 ms |
| ndarray | arange(1M)·1.5+2.25, sum | 25.6 | 7.0 (NumPy) | identical sum |
| re | log-line findall (50k lines, module-level and compiled-once), `\s+` sub + split over 3.7 MB | 201 / ~200 / 243 / 313 | 59 / 56 / 162 / 144 (`re` C engine) | identical checksums (4281543, includes compiled count); ~1.5–3.6× slower than CPython's C engine after the 2026-12-11 profile-guided fixes (per-operation VM workspace reuse, threadvar workspace pool, compile-cache memo, 128-bit ASCII charset bitmaps tested inline, presized UTF-8 decode/encode, literal-prefix search skip; was 2490/3297/2215). Still exponential on nested-quantifier catastrophes like CPython's backtracker |
| hashlib | MD5/SHA-256/SHA-512 over 10 MB deterministic data | 111 / 191 / 120 ms (90 / 52 / 83 MB/s) | 15 / 20 / 13 ms (`hashlib` OpenSSL) | identical digests; pure-Pascal cores are ~7–10× slower than OpenSSL's optimised assembly (expected; recorded honestly) |

## Pairs

- `bench_json` — Json unit vs `json.dumps(..., separators=(',', ':'))`.
- `bench_csv` — Csv unit round-trip vs `csv` reader/writer.
- `bench_sort` — in-bench quicksort vs `list.sort` (same LCG data).
- `bench_statistics` — Statistics unit (`Mean`/`Median`/`Stdev`) vs
  `statistics` module (same LCG-derived data).
- `bench_ndarray` — NDArray unit (`Arange`/`MulScalar`/`AddScalar`/
  `SumAll`) vs NumPy.
- `bench_re` — Re unit (log-line `findall`, `sub`, `split`) vs
  Python `re` (same LCG data).
- `bench_hashlib` — HashLib unit (MD5/SHA-256/SHA-512 over 10 MB)
  vs Python `hashlib` (OpenSSL).
- `bench_zlib` — ZlibX unit vs Python `zlib` (same LCG data).

## Float formatting (2026-12-11, development Mac, -O3)

`bench_formatfloat` formats 100,000 deterministic doubles four ways
(no Python pair; SysUtils.Format is the baseline):

| Conversion | FPC (ms / 100k) | Notes |
| --- | ---: | --- |
| FormatX `%.2f` (exact, fast path) | 58 | was 485 before the fast path |
| FormatX `%f` (exact, fast path) | 61 | was 612 |
| FormatX `%e` (exact) | 1334 | exact-only path, no fast path yet |
| FormatX `%g` (exact) | 1290 | exact-only path, no fast path yet |
| SysUtils `%.2f` (baseline) | 52 | half-away rounding, not CPython-exact |

The `%f` fast path uses Extended arithmetic with a wide tie margin
and falls back to exact BigNum rounding near .5 boundaries and for
large magnitudes, so output stays bit-identical to the exact path
(verified: 224 random-double cases vs CPython `%`, 0 mismatches).

## zlib (2026-12-28, Linux x86_64 in a cloud container, -O3)

`bench_zlib` compresses and decompresses 10 MB of log lines with ZlibX and
with Python's `zlib` (C library 1.3). The compressed bytes are identical.

| Work | FPC (avg ms) | Python (avg ms) |
| --- | ---: | ---: |
| compress, level 1 | 107 | 78 |
| compress, level 6 | 238 | 175 |
| compress, level 9 | 767 | 667 |
| decompress, level 1 | 52 | 36 |
| decompress, level 6 | 36 | 27 |
| decompress, level 9 | 37 | 22 |
| crc32 | 6.8 | 3.6 |
| adler32 | 3.8 | 3.0 |
