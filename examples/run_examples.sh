#!/bin/sh
# run_examples.sh - build and run every demo in examples/.
# Exits non-zero if any demo fails to compile or run.
# Binaries go to examples/build/ (gitignored).

set -u
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BUILD="$ROOT/examples/build"
mkdir -p "$BUILD"
FAIL=0

for src in "$ROOT"/examples/*_demo.pas; do
    name=$(basename "$src" .pas)
    echo ""
    echo "######## $name ########"
    if ! fpc -O2 -B "-Fu$ROOT/units/fpc/*/" "-Fu$ROOT/units/extras/*/" \
            -FE"$BUILD" -o"$BUILD/$name" "$src" >/dev/null; then
        echo "COMPILE FAIL: $name"
        FAIL=1
        continue
    fi
    if ! "$BUILD/$name"; then
        echo "RUN FAIL: $name"
        FAIL=1
    fi
done

echo ""
echo "Examples: FAIL flag = $FAIL"
exit $FAIL
