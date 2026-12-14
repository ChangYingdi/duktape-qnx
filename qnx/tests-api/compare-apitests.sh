#!/bin/sh
# Host-side pass/fail comparison for an on-target API test run.
#
# Usage: sh compare-apitests.sh <results-dir>
#   <results-dir> contains <name>.out files produced by run-apitests.sh.
# Each .out is diffed against qnx/tests-api/expected/<name>.expected
# (the /*=== ... ===*/ block from the upstream test case). Prints one
# line per test and a final pass count. Exit code = number of failures.
set -u
cd "$(dirname "$0")/../.."
EXP=$PWD/qnx/tests-api/expected
RES=${1:?usage: compare-apitests.sh <results-dir>}
pass=0; fail=0; missing=0

for e in "$EXP"/*.expected; do
    name=$(basename "$e" .expected)
    out="$RES/$name.out"
    if [ ! -f "$out" ]; then
        echo "MISSING  $name (no output captured)"
        missing=$((missing+1))
        continue
    fi
    if diff -u "$e" "$out" > "$RES/$name.diff" 2>&1; then
        echo "PASS     $name"
        rm -f "$RES/$name.diff"
        pass=$((pass+1))
    else
        echo "FAIL     $name (diff: $name.diff)"
        fail=$((fail+1))
    fi
done
echo "apitests result: $pass passed, $fail failed, $missing missing (of $((pass+fail+missing)))"
[ "$fail" -eq 0 ] && [ "$missing" -eq 0 ]
