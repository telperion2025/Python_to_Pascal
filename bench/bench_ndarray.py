"""NDArray benchmark: arange(1M) * 1.5 + 2.25, sum, via NumPy."""
import time
import numpy as np

N = 1000000
REPS = 20

total = 0.0
s = 0.0
for _ in range(REPS):
    t0 = time.perf_counter()
    a = np.arange(N, dtype=np.float64)
    b = a * 1.5 + 2.25
    s = b.sum()
    total += time.perf_counter() - t0
print(f'ndarray_numpy: n={N} avg_ms={total / REPS * 1000:.1f} sum={s:.4f}')
