# NOTICE

This project ports Python standard-library functionality to Free Pascal.
CPython and its standard library are Copyright (c) Python Software Foundation
and are licensed under the Python Software Foundation License Version 2
(PSF-2.0).

Units in this project are translated from CPython source (Python or C), and
are therefore derivative works of PSF-licensed code. Each unit header names its
Python source module; per-file change summaries are recorded below, per the
license's redistribution terms.

## Translated units

| Unit | Python module | CPython source file | Changes |
| --- | --- | --- | --- |
| units/fpc/Statistics | statistics | Lib/statistics.py (3.12 branch, SHA db108b3) | Float-only (Double) v0.1: exact-Fraction accumulation (_sum/_ss) replaced by Shewchuk fsum + two-pass squared-deviation sums; sumprod replaced by Neumaier compensated dot product; sorted()/bisect translated to a private insertion sort and binary searches; StatisticsError -> EStatisticsError (EArgumentException); quantile method strings -> TQuantileMethod enum; LinearRegression namedtuple -> TLinearRegression record. Deferred with documented reasons: NormalDist (needs RandomX + erf), Spearman correlation (needs _rank), string/nominal mode (needs StringX). Golden values generated from real CPython 3.12. |
