#!/bin/sh
# On-target smoke runner for the Duktape QNX 8.0 port.
#
# Runs inside the QNX guest. Covers, in order:
#   - REPL over stdin (piped line, no tty)
#   - script-file execution by absolute path (file loading provider)
#   - script-file execution by relative path from another cwd
#   - the four smoke scripts (version / arith / array+json / date)
# Every duk invocation's output is echoed to the console (captured in the
# serial log) and also saved under $OUT for later retrieval.
#
# Usage: sh run-smoke.sh [DUK_BIN] [SMOKE_DIR] [OUT_DIR]
DUK=${1:-/usr/local/bin/duk}
DIR=${2:-/usr/local/share/duktape/smoke}
OUT=${3:-/tmp/duktape-smoke-results}
mkdir -p "$OUT"

echo "### SMOKE repl-stdin"
printf 'print("REPL_OK", 6*7);\n' | "$DUK" > "$OUT/00-repl.out" 2>&1
echo "rc=$?"
cat "$OUT/00-repl.out"

for f in 01-version 02-arith 03-array-json 04-date; do
    echo "### SMOKE $f (absolute path)"
    "$DUK" "$DIR/$f.js" > "$OUT/$f.out" 2>&1
    echo "rc=$?"
    cat "$OUT/$f.out"
done

echo "### SMOKE 01-version (relative path, cwd=$DIR)"
(cd "$DIR" && "$DUK" 01-version.js) > "$OUT/01-version-relpath.out" 2>&1
echo "rc=$?"
cat "$OUT/01-version-relpath.out"

echo "### SMOKE done"
