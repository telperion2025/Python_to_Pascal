"""CSV parse+format benchmark: 50k rows x 4 cols. See README.md."""
import csv, io, time

N = 50000
REPS = 10

lines = ['id,name,value,tag']
for i in range(1, N + 1):
    lines.append(f'{i},item-{i},{i * 1.25:.2f},"tag, x"')
text = '\n'.join(lines) + '\n'

total = 0.0
rows = []
out = ''
for _ in range(REPS):
    t0 = time.perf_counter()
    rows = list(csv.reader(io.StringIO(text)))
    buf = io.StringIO()
    csv.writer(buf).writerows(rows)
    out = buf.getvalue()
    total += time.perf_counter() - t0
checksum = sum(len(r) for r in rows)
print(f'csv_roundtrip_python: rows={len(rows)} cols={len(rows[0])} '
      f'out_chars={len(out)} checksum={checksum} avg_ms={total / REPS * 1000:.1f}')
