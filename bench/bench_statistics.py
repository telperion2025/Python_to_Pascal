"""Statistics benchmark: mean+median+stdev over 200k doubles via the
statistics module (exact Fraction arithmetic). See README.md."""
import statistics, time

N = 200000
REPS = 3

state = 987654321
data = []
for _ in range(N):
    state = (state * 1103515245 + 12345) & 0xFFFFFFFF
    data.append(((state >> 8) & 0xFFFFFF) / 16777216.0 * 1000.0)

total = 0.0
m = med = sd = 0.0
for _ in range(REPS):
    t0 = time.perf_counter()
    m = statistics.mean(data)
    med = statistics.median(data)
    sd = statistics.stdev(data)
    total += time.perf_counter() - t0
print(f'statistics_python: n={N} avg_ms={total / REPS * 1000:.1f} '
      f'mean={m:.4f} median={med:.4f} stdev={sd:.4f}')
