#!/bin/sh
# On-target runner for the Duktape demo app (cold-chain controller).
#
# Runs inside the QNX guest. The three demo scripts share one Duktape
# context and are evaluated in order: rules.js (JSON config), sensors.js
# (deterministic feed), controller.js (control loop).
#
# Usage: sh run-demo.sh [DUK_BIN] [DEMO_DIR] [OUT_DIR]
DUK=${1:-/usr/local/bin/duk}
DIR=${2:-/usr/local/share/duktape/demo}
OUT=${3:-/tmp/duktape-demo-results}
mkdir -p "$OUT"

echo "### DEMO coldstore (duk + rules.js + sensors.js + controller.js)"
"$DUK" "$DIR/rules.js" "$DIR/sensors.js" "$DIR/controller.js" \
    > "$OUT/demo.out" 2>&1
echo "rc=$?"
cat "$OUT/demo.out"
echo "### DEMO done"
