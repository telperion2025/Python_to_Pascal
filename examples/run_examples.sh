#!/bin/sh
# run_examples.sh - build and run every demo in examples/.
# Each demo's stdout is compared with examples/<demo>.expected (after
# replacing loopback port numbers with PORT, since web_demo picks a free
# port). Exits non-zero if any demo fails to compile, fails to run, or
# prints something other than its expected output.
# The *_form.pas programs open windows, so they are compiled only.
# Binaries and logs go to examples/build/ (gitignored).
#
# To refresh an expected file after an intended change:
#   examples/build/<demo> | sed -E 's/127\.0\.0\.1:[0-9]+/127.0.0.1:PORT/g' \
#     > examples/<demo>.expected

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
            -FE"$BUILD" -o"$BUILD/$name" "$src" > "$BUILD/$name.compile.log" 2>&1; then
        cat "$BUILD/$name.compile.log"
        echo "COMPILE FAIL: $name"
        FAIL=1
        continue
    fi
    if ! "$BUILD/$name" > "$BUILD/$name.out" 2> "$BUILD/$name.err"; then
        cat "$BUILD/$name.out" "$BUILD/$name.err"
        echo "RUN FAIL: $name"
        FAIL=1
        continue
    fi
    cat "$BUILD/$name.out"
    expected="$ROOT/examples/$name.expected"
    if [ -f "$expected" ]; then
        sed -E 's/127\.0\.0\.1:[0-9]+/127.0.0.1:PORT/g' "$BUILD/$name.out" \
            > "$BUILD/$name.normalised"
        if ! diff -u "$expected" "$BUILD/$name.normalised" > "$BUILD/$name.diff"; then
            cat "$BUILD/$name.diff"
            echo "OUTPUT MISMATCH: $name (see diff above)"
            FAIL=1
        fi
    else
        echo "NO EXPECTED OUTPUT: $name (add examples/$name.expected)"
        FAIL=1
    fi
done

for src in "$ROOT"/examples/*_form.pas; do
    name=$(basename "$src" .pas)
    echo ""
    echo "######## $name (compile only) ########"
    if ! fpc -O2 -B "-Fu$ROOT/units/fpc/*/" "-Fu$ROOT/units/extras/*/" \
            -FE"$BUILD" -o"$BUILD/$name" "$src" > "$BUILD/$name.compile.log" 2>&1; then
        cat "$BUILD/$name.compile.log"
        echo "COMPILE FAIL: $name"
        FAIL=1
    fi
done

echo ""
echo "Examples: FAIL flag = $FAIL"
exit $FAIL
