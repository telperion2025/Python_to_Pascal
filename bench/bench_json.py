"""JSON dump benchmark: 5000 objects, compact separators. See README.md."""
import json, time

N = 5000
REPS = 20

root = [{'name': f'item-{i} padding padding padding', 'value': i * 1.5, 'score': i}
        for i in range(N)]
total = 0.0
s = ''
for _ in range(REPS):
    t0 = time.perf_counter()
    s = json.dumps(root, separators=(',', ':'))
    total += time.perf_counter() - t0
print(f'json_dump_python: chars={len(s)} avg_ms={total / REPS * 1000:.1f}')
