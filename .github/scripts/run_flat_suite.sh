#!/bin/sh
# run_flat_suite.sh - build and run every dialect test in a flat directory.
#
# For units/turbo_pascal (tp_) and units/mac_pascal (mac_): units and their
# tests live in one directory, so dependencies are found in the working
# directory. The {$mode tp} / {$mode macpas} directive is inside each unit.
# Collects failures and exits non-zero if any test fails.
#
# Usage: run_flat_suite.sh <dir>            e.g. units/turbo_pascal

set -u
DIR="${1:?usage: run_flat_suite.sh <dir>}"
FAIL=0
BUILT=0

for testfile in "$DIR"/test_*.pas; do
    [ -f "$testfile" ] || continue
    name=$(basename "$testfile" .pas)
    echo "== $name =="
    if (cd "$DIR" && fpc -vew -B "${name}.pas" > /tmp/fpc_out.txt 2>&1); then
        if (cd "$DIR" && "./${name}" > /tmp/test_out.txt 2>&1); then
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

echo "Flat suite ($DIR): $BUILT test runner(s) passed, FAIL flag = $FAIL"
exit $FAIL
