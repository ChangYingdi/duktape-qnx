#!/bin/sh
# Cross-compile the upstream API test core subset for QNX 8.0 x86_64.
#
# Each case is built exactly the way upstream's runtests does it:
#   [api_test_preamble.h content] + cases/<name>.c   (one TU, defines test())
#   + api_test_main.c                                (heap + print/alert + main)
#   + the port's generated duktape.c (with the QNX duk_config.h)
#
# Prerequisite: source ~/qnx800/qnxsdp-env.sh; run ./qnx/build.sh first so
# qnx/generated/ and build/libduktape.a exist (only generated/ is used here).
# Output: build/apitests/<name> (ELF x86-64 QNX) + build-apitests.log
set -u
cd "$(dirname "$0")/../.."
ROOT=$(pwd)
GEN=$ROOT/qnx/generated
TA=$ROOT/qnx/tests-api
OUT=$ROOT/build/apitests
mkdir -p "$OUT" "$ROOT/build/apitest-tmp"

QCC="qcc -Vgcc_ntox86_64"
OPTS="-O2 -std=c99 -Wall -I$GEN -I$TA"
LOG=$ROOT/build/build-apitests.log
: > "$LOG"
pass=0; fail=0; failed=""

for src in "$TA"/cases/*.c; do
    name=$(basename "$src" .c)
    combined="$ROOT/build/apitest-tmp/$name-combined.c"
    cat "$TA/api_test_preamble.h" "$src" > "$combined"
    if $QCC $OPTS -o "$OUT/$name" "$combined" "$TA/api_test_main.c" "$GEN/duktape.c" -lm >> "$LOG" 2>&1; then
        echo "BUILD OK   $name" | tee -a "$LOG"
        pass=$((pass+1))
    else
        echo "BUILD FAIL $name (see log above)" | tee -a "$LOG"
        fail=$((fail+1)); failed="$failed $name"
    fi
done
echo "apitests build: $pass ok, $fail failed:${failed:- none}" | tee -a "$LOG"
[ "$fail" -eq 0 ]
