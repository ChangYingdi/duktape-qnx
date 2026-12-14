#!/bin/sh
# On-target runner for the upstream API test core subset (QNX guest).
#
# Runs every test binary in $BIN once, saves stdout+stderr to
# $OUT/<name>.out, and prints one summary line per test to the console
# (captured in the serial log). Pass/fail is decided host-side afterwards
# by compare-apitests.sh, which diffs each .out against the expected
# block extracted from the upstream test case (expected/<name>.expected).
#
# Usage: sh run-apitests.sh [BIN_DIR] [OUT_DIR]
BIN=${1:-/usr/local/lib/duktape/apitests}
OUT=${2:-/tmp/duktape-apitest-results}
mkdir -p "$OUT"

for t in "$BIN"/test-*; do
    [ -x "$t" ] || continue
    name=$(basename "$t")
    echo "### APITEST $name"
    "$t" > "$OUT/$name.out" 2>&1
    echo "rc=$?"
    cat "$OUT/$name.out"
done
echo "### APITEST done"
