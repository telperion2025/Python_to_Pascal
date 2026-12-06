# NOTICE

This project ports Python standard-library functionality to Free Pascal.
CPython and its standard library are Copyright (c) Python Software Foundation
and are licensed under the Python Software Foundation License Version 2
(PSF-2.0).

Units in this project are translated from CPython source (Python or C), and
are therefore derivative works of PSF-licensed code. Each unit header names its
Python source module; per-file change summaries are recorded below, per the
license's redistribution terms.

## Licensing of this repository

This project's own original code and documentation are MIT-licensed (see
`LICENSE`). That MIT grant does **not** — and cannot — relicense
CPython-derived material: every translated unit remains under PSF-2.0.
The full PSF-2.0 text is in `LICENSE-PSF.txt`; redistributing a translated
unit requires retaining the PSF copyright notice and license text and a
brief summary of changes (the table below satisfies the summary term).
Rule of thumb for any file: its header (and the table below) names a
CPython module → PSF-2.0 derivative; no Python source named → original
to this project, MIT.

## Translated units

| Unit | Python module | CPython source file | Changes |
| --- | --- | --- | --- |
| units/fpc/Statistics | statistics | Lib/statistics.py (3.12 branch, SHA db108b3) | Float-only (Double) v0.1: exact-Fraction accumulation (_sum/_ss) replaced by Shewchuk fsum + two-pass squared-deviation sums; sumprod replaced by Neumaier compensated dot product; sorted()/bisect translated to a private insertion sort and binary searches; StatisticsError -> EStatisticsError (EArgumentException); quantile method strings -> TQuantileMethod enum; LinearRegression namedtuple -> TLinearRegression record. Deferred with documented reasons: NormalDist (needs RandomX + erf), Spearman correlation (needs _rank), string/nominal mode (needs StringX). Golden values generated from real CPython 3.12. Compile fix (2026-12-06, first FPC 3.2.2 build): closed the unterminated unit-header comment (whole file was inside a comment); split `DX, DY` initialized declarations in Covariance/Correlation; rewrote the FSum inner loop to CPython math.fsum's compaction (`partials[W:] = [X]`, top-down exact final pass) — the previous version appended remainders without consuming partials and double-counted (16/47 golden tests failed). No golden values changed; 47/47 tests pass warning-free. Review fix (2026-12-06): implemented the `linear_regression(proportional=True)` branch (uncentred fit through origin, previously silently omitted) with golden tests; `Correlation` gained a `TCorrelationMethod` parameter (`cmLinear` default, `cmRanked` raises `EStatisticsError` until `_rank`/Spearman lands) so the signature matches CPython. Documented deviations (2026-12-06): Python optional arguments split into separate routines (`FMeanWeighted`, `HarmonicMeanWeighted`, `VarianceWithXbar`, `PvarianceWithMu`, `StdevWithXbar`, `PstdevWithMu`) so the portable core needs no default parameters; `HarmonicMean` rejects negatives up front (CPython's lazy `_fail_neg` returns 0 for `[0, -1]`); `Stdev`/`Pstdev` use Double `Sqrt` (CPython: correctly-rounded sqrt of the exact fraction; ≤1 ulp difference). Test hardening: `CheckNear` gained an absolute tolerance floor; added coverage for weighted means, quantile boundaries/defaults, centre-argument variants, `MedianGrouped` intervals, and mismatch/empty/zero raises. 92/92 tests pass. Refactor (2026-12-06): private bisect loops replaced by the Bisect unit (build with `-Fu../Bisect`); `correlation(method='ranked')` implemented via a private `_rank` translation (ties averaged, ranks centred on zero) with golden tests — 96/96 tests pass. |
| units/fpc/Bisect | bisect | Modules/_bisectmodule.c + Lib/bisect.py (3.12 branch, SHA 40533a4) | Float-only (Double) v0.1: Python sequences -> open arrays of Double; `key=` callable -> `TKeyFunction` function pointer (nil = none), applied to elements in `bisect_*` and to `x` in `insort_*` as in CPython; `hi=None` -> `Hi=-1` sentinel (CPython C convention); ValueError/IndexError -> `EBisectError`, with probe-faithful out-of-range behaviour for `hi > len` (raises only if a probe lands past the end); aliases `Bisect`/`Insort` retained (alias called qualified as `Bisect.Bisect` due to unit-name clash). Statistics' `MedianGrouped` now delegates to this unit (refactored 2026-12-06). Golden values from real CPython 3.12; 32/32 tests pass warning-free. |
| units/fpc/Heap | heapq | Lib/heapq.py + Modules/_heapqmodule.c (3.12 branch, SHA 40533a4) | Float-only (Double) v0.1: sift routines translated step-for-step from heapq.py, so internal heap arrangements match CPython exactly; `nlargest`/`nsmallest` below use CPython's decorated (key, order) general algorithm unified for key/no-key (the n==1 and n>=len shortcut paths are observably equivalent and not ported separately — first-wins and stable tie order preserved by the order counters); `merge` is eager/materialised (Python: lazy generator over `*iterables` → `array of TDoubleArray` + out array), tie order incl. `reverse=True` preserved; CPython private `_heapify_max`/`_heappop_max`/`_heapreplace_max` ported as public `HeapifyMax`/`HeappopMax`/`HeapreplaceMax`; IndexError -> `EHeapError` ('index out of range'). Golden values from real CPython 3.12; 54/54 tests pass warning-free. |
