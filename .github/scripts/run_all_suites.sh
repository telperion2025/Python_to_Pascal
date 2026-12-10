#!/bin/sh
# run_all_suites.sh - FPC sweep: reference suite + checked suite.
#
# Dialect down-ports (tp_/mac_/lisa_) live on the `downports` branch and
# are not run from main. This script mirrors the two FPC CI jobs:
#   1. units/fpc  (reference suite, plain)
#   2. units/fpc  (checked: -Cr -Co -Sew, warnings halt)
#
# Usage: sh .github/scripts/run_all_suites.sh
# Exits non-zero if any suite fails. Compile artifacts stay in the unit
# directories (they are gitignored).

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

echo ""
echo "######## FPC checked suite (-Cr -Co -Sew) ########"
if FPC_EXTRA_FLAGS="-Cr -Co -Sew" sh .github/scripts/run_fpc_suite.sh units/fpc; then
    :
else
    echo "FAILED: FPC checked suite"
    FAIL=1
fi

echo ""
echo "All suites: FAIL flag = $FAIL"
exit $FAIL
