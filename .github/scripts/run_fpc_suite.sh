#!/bin/sh
# run_fpc_suite.sh - build and run every FPC reference unit test.
#
# Builds each test_*.pas of a unit with -Fu pointing at all sibling unit dirs so
# FPC auto-compiles dependencies from source. Collects failures and exits
# non-zero if any unit fails to compile or its runner exits non-zero.
#
# Usage: run_fpc_suite.sh [units-root]   (default: units/fpc)
# FPC_EXTRA_FLAGS (space-separated, optional) adds flags to every build,
# e.g. FPC_EXTRA_FLAGS="-Cr -Co -Sew" for the checked/warnings-as-errors CI job.
# FPC_DEP_FLAGS (optional) adds extra -Fu search paths, e.g. for units/extras
# depending on units/fpc: FPC_DEP_FLAGS="-Fu../../fpc/*/"
# FPC_SKIP_FILE (optional) names a file of units to skip, one per line as
# "Name  # reason"; blank lines and lines starting with # are ignored. Used by
# the Windows job for units that have no Windows backend yet.

set -u
FPC_EXTRA_FLAGS="${FPC_EXTRA_FLAGS:-}"
FPC_DEP_FLAGS="${FPC_DEP_FLAGS:-}"
FPC_SKIP_FILE="${FPC_SKIP_FILE:-}"
SKIPPED=0
ROOT="${1:-units/fpc}"
FAIL=0
BUILT=0

for dir in "$ROOT"/*/; do
    [ -d "$dir" ] || continue
    name=$(basename "$dir")
    if [ -n "$FPC_SKIP_FILE" ]; then
        reason=$(sed -n "s/^${name}[[:space:]]*#[[:space:]]*//p" "$FPC_SKIP_FILE" | head -n 1)
        if grep -q "^${name}\([[:space:]]\|\$\)" "$FPC_SKIP_FILE"; then
            echo "SKIP $name (${reason:-listed in $FPC_SKIP_FILE})"
            SKIPPED=$((SKIPPED + 1))
            continue
        fi
    fi
    testfile="$dir/test_${name}.pas"
    if [ ! -f "$testfile" ]; then
        echo "SKIP $name (no test_${name}.pas)"
        continue
    fi
    # test_<Name>.pas, and tests of further units in the same directory
    for testfile in "$dir"test_*.pas; do
        test=$(basename "$testfile" .pas)
        test=${test#test_}
        echo "== $test =="
        if (cd "$dir" && fpc -vew -B $FPC_EXTRA_FLAGS $FPC_DEP_FLAGS -Fu../*/ "test_${test}.pas" > /tmp/fpc_out.txt 2>&1); then
            if (cd "$dir" && "./test_${test}" > /tmp/test_out.txt 2>&1); then
                tail -n 1 /tmp/test_out.txt
                BUILT=$((BUILT + 1))
            else
                echo "RUN FAIL: $test"
                cat /tmp/test_out.txt
                FAIL=1
            fi
        else
            echo "COMPILE FAIL: $test"
            cat /tmp/fpc_out.txt
            FAIL=1
        fi
    done
done

echo "FPC suite: $BUILT test runner(s) passed, $SKIPPED skipped, FAIL flag = $FAIL"
exit $FAIL
