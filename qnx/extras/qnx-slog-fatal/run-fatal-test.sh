#!/bin/sh
# On-target runner for the slog2 fatal-handler proof.
#
# Runs inside the QNX guest. The test binary is *expected* to abort:
# the pass condition is the handler's stderr marker in the output plus
# a non-zero (abort) exit status, not rc=0.
#
# Usage: sh run-fatal-test.sh [TEST_BIN] [OUT_DIR]
BIN=${1:-/usr/local/bin/duk-fatal-test}
OUT=${2:-/tmp/duktape-fatal-results}
mkdir -p "$OUT"

echo "### FATALTEST slog2 handler proof ($BIN)"
"$BIN" > "$OUT/fatal.out" 2>&1
rc=$?
echo "rc=$rc (non-zero/abort expected)"
cat "$OUT/fatal.out"
if grep -q "DUKTAPE-FATAL (slog2+stderr):" "$OUT/fatal.out" && [ "$rc" -ne 0 ]; then
    echo "FATALTEST RESULT: PASS (handler fired, process aborted)"
else
    echo "FATALTEST RESULT: FAIL"
fi
echo "### FATALTEST done"
