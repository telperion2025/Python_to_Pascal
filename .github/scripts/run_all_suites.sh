#!/bin/sh
# run_all_suites.sh - FPC-first sweep + existing downports + lint.
#
# Runs existing checks in one go; FPC work isn't blocked on downports,
# but shared pushes in this checkout must not regress committed downports.
#   1. units/fpc           (FPC reference suite; primary target)
#   2. units/turbo_pascal  (FPC {$mode tp}; downports branch checks)
#   3. units/mac_pascal    (FPC {$mode macpas}; downports branch checks)
#   4. units/lisa_pascal   (FPC default mode; lisa sources are linted too)
#   5. src/lisa_lint.py    (Clascal-era subset contract)
#
# Usage: sh .github/scripts/run_all_suites.sh
# Exits non-zero if any suite or the lint fails. Compile artifacts stay in
# the unit directories (they are gitignored); clean them with the exact
# executable names if desired.

set -u
FAIL=0

run() {
    name="$1"
    shift
    echo ""
    echo "######## $name ########"
    if sh "$@"; then
        :
    else
        echo "FAILED: $name"
        FAIL=1
    fi
}

run "FPC reference suite" .github/scripts/run_fpc_suite.sh units/fpc
run "Turbo Pascal dialect" .github/scripts/run_flat_suite.sh units/turbo_pascal
run "Macintosh Pascal dialect" .github/scripts/run_flat_suite.sh units/mac_pascal
run "Lisa dialect" .github/scripts/run_flat_suite.sh units/lisa_pascal

echo ""
echo "######## Lisa subset lint ########"
if python3 src/lisa_lint.py units/lisa_pascal; then
    :
else
    echo "FAILED: Lisa lint"
    FAIL=1
fi

echo ""
echo "All suites: FAIL flag = $FAIL"
exit $FAIL
