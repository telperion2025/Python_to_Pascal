"""Integer sort benchmark: 1M LCG values (same generator as the FPC
bench). Python side uses built-in sorted() (Timsort in C)."""
import time

N = 1000000
REPS = 5

state = 123456789
orig = []
for _ in range(N):
    state = (state * 1103515245 + 12345) & 0xFFFFFFFF
    orig.append((state >> 16) & 0x7FFF)

total = 0.0
a = []
for _ in range(REPS):
    a = list(orig)
    t0 = time.perf_counter()
    a.sort()
    total += time.perf_counter() - t0
checksum = sum(v * (i + 1) for i, v in enumerate(a))
print(f'sort_python: n={N} avg_ms={total / REPS * 1000:.1f} checksum={checksum}')
