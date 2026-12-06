#!/bin/sh
# run_fpc_suite.sh - build and run every FPC reference unit test.
#
# Builds each test_<Name>.pas with -Fu pointing at all sibling unit dirs so
# FPC auto-compiles dependencies from source. Collects failures and exits
# non-zero if any unit fails to compile or its runner exits non-zero.
#
# Usage: run_fpc_suite.sh [units-root]   (default: units/fpc)

set -u
ROOT="${1:-units/fpc}"
FAIL=0
BUILT=0

for dir in "$ROOT"/*/; do
    [ -d "$dir" ] || continue
    name=$(basename "$dir")
    testfile="$dir/test_${name}.pas"
    if [ ! -f "$testfile" ]; then
        echo "SKIP $name (no test_${name}.pas)"
        continue
    fi
    echo "== $name =="
    if (cd "$dir" && fpc -vew -B -Fu../*/ "test_${name}.pas" > /tmp/fpc_out.txt 2>&1); then
        if (cd "$dir" && "./test_${name}" > /tmp/test_out.txt 2>&1); then
            tail -n 1 /tmp/test_out.txt
            BUILT=$((BUILT + 1))
        else
            echo "RUN FAIL: $name"
            cat /tmp/test_out.txt
            FAIL=1
        fi
    else
        echo "COMPILE FAIL: $name"
        cat /tmp/fpc_out.txt
        FAIL=1
    fi
done

echo "FPC suite: $BUILT test runner(s) passed, FAIL flag = $FAIL"
exit $FAIL
