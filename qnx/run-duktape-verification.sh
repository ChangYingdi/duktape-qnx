#!/bin/sh
# Guest-side master verification script for the Duktape QNX 8.0 port.
# Installed into the QEMU image as /usr/local/bin/run-duktape-verification.sh.
# Runs the smoke suite and the API test core subset back to back; all
# output goes to the console so the host can capture the serial log.
# Result files are also kept under /tmp for optional retrieval.
echo "=== DUKTAPE VERIFICATION START ==="
uname -a
echo "--- smoke ---"
sh /usr/local/share/duktape/smoke/run-smoke.sh \
    /usr/local/bin/duk \
    /usr/local/share/duktape/smoke \
    /tmp/duktape-smoke-results
echo "--- api tests ---"
sh /usr/local/lib/duktape/apitests/run-apitests.sh \
    /usr/local/lib/duktape/apitests \
    /tmp/duktape-apitest-results
echo "=== DUKTAPE VERIFICATION END ==="
