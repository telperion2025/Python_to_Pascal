#!/usr/bin/env python3
"""Python counterpart of bench_re.pas: same LCG data, same work."""
import re
import time

N = 50000
state = 987654321


def next_rand():
    global state
    state = (state * 1103515245 + 12345) & 0xFFFFFFFF
    return (state >> 8) & 0xFFFFFF


lines = []
text = ''
for _ in range(N):
    line = (f"2026-12-11T10:00:00 INFO worker-{next_rand() % 64} "
            f"processed item {next_rand() % 100000} in "
            f"{next_rand() % 900 + 10}ms status=ok")
    lines.append(line)
    text += line + '   '

pat = re.compile(r'^(\d{4}-\d{2}-\d{2})T(\d{2}:\d{2}:\d{2}) (\w+) worker-(\d+) processed item (\d+) in (\d+)ms')
t0 = time.perf_counter()
count = 0
for line in lines:
    count += len(pat.findall(line))
findall_ms = (time.perf_counter() - t0) * 1000

# Realistic loop usage: pat was compiled once above and reused.
t0 = time.perf_counter()
count_c = 0
for line in lines:
    count_c += len(pat.findall(line))
compiled_ms = (time.perf_counter() - t0) * 1000

t0 = time.perf_counter()
subbed = re.sub(r'\s+', ' ', text)
sub_ms = (time.perf_counter() - t0) * 1000

t0 = time.perf_counter()
parts = re.split(r'\s+', text)
split_ms = (time.perf_counter() - t0) * 1000

print(f're_sub_ms={sub_ms:.0f} len={len(subbed)}')
print(f're_split_ms={split_ms:.0f} parts={len(parts)}')
print(f're_findall_ms={findall_ms:.0f} lines={N} matched={count}')
print(f're_findall_compiled_ms={compiled_ms:.0f} matched={count_c}')
print(f'checksum={len(subbed) + len(parts) + count + count_c}')
