#!/bin/sh
# Guest-side phase-3 runner for the Duktape QNX 8.0 port: the demo app
# and the slog2 fatal-handler proof. Installed into the QEMU image as
# /usr/local/bin/run-phase3-demo.sh and auto-run at boot after the
# phase-2 verification suite (see image/local/snippets/post_start.custom).
# All output goes to the console so the host can capture the serial log.
echo "=== DUKTAPE PHASE3 DEMO START ==="
uname -a
echo "--- demo app: coldstore controller ---"
sh /usr/local/share/duktape/demo/run-demo.sh \
    /usr/local/bin/duk \
    /usr/local/share/duktape/demo \
    /tmp/duktape-demo-results
echo "--- slog2 fatal handler proof ---"
sh /usr/local/share/duktape/fataltest/run-fatal-test.sh \
    /usr/local/bin/duk-fatal-test \
    /tmp/duktape-fatal-results
echo "=== DUKTAPE PHASE3 DEMO END ==="
