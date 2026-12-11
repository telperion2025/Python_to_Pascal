#!/usr/bin/env python3
"""Python counterpart of bench_hashlib.pas: same data, OpenSSL-backed."""
import hashlib
import time

N = 10000000
data = bytes((i * 31 + 7) % 256 for i in range(N))

for name in ("md5", "sha256", "sha512"):
    t0 = time.perf_counter()
    digest = hashlib.new(name, data).hexdigest()
    ms = (time.perf_counter() - t0) * 1000
    print(f"{name} hex={digest}")
    print(f"{name}_ms={ms:.0f}")
