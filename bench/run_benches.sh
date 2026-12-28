#!/bin/sh
# Build (FPC -O3) and run all benchmarks; print FPC + Python lines.
set -u
cd "$(dirname "$0")/.." || exit 1
FAIL=0
for name in json csv sort statistics ndarray re hashlib zlib; do
    echo "== $name =="
    fpc -O3 -B -Fuunits/fpc/Json -Fuunits/fpc/MathX -Fuunits/fpc/PyTypes \
        -Fuunits/fpc/Csv -Fuunits/fpc/Statistics -Fuunits/fpc/Bisect \
        -Fuunits/fpc/RandomX -Fuunits/fpc/NDArray -Fuunits/fpc/HashMap -Fuunits/fpc/Re -Fuunits/fpc/HashLib -Fuunits/fpc/StreamX \
        '-Fuunits/fpc/*/' \
        "bench/bench_${name}.pas" -o"bench/bench_${name}" >/tmp/bench_build.log 2>&1 \
        || { echo "BUILD FAIL $name"; cat /tmp/bench_build.log; FAIL=1; continue; }
    "./bench/bench_${name}" || FAIL=1
    /opt/local/bin/python3.12 "bench/bench_${name}.py" || python3 "bench/bench_${name}.py" || FAIL=1
done
exit $FAIL
