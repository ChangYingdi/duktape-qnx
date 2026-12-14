# QEMU image content plan — Duktape on-target verification (phase 2)

Status: **built and booted 2026-12-01.** The image was built with
mkqnximage from this repo's `image/` working dir (payload split:
small items in the IFS, API subset in the data partition behind an
IFS symlink — see the BUILDLOG.md "Phase 2 closing" entry), booted
in QEMU, and the verification auto-ran at boot via
`post_start.custom`. Results: smoke all rc=0, API subset 19/19,
date/time and file-loading providers confirmed working.
Evidence in `evidence/`. The text below is the original plan,
kept for reference.

## Payload staged in this repo

| Guest path | Source in repo | Notes |
|---|---|---|
| `/usr/local/bin/duk` | `build/duk` | phase-1 cross-compiled CLI (ELF64 x86-64, verified) |
| `/usr/local/share/duktape/smoke/*.js` | `qnx/smoke/0*.js` | version / arith / array+JSON / date |
| `/usr/local/share/duktape/smoke/run-smoke.sh` | `qnx/smoke/run-smoke.sh` | REPL + abs/rel path file-load + 4 scripts |
| `/usr/local/lib/duktape/apitests/test-*` | `build/apitests/test-*` | 19 upstream API (final subset; a 20th case was dropped as upstream-skipped) cases, cross-compiled |
| `/usr/local/lib/duktape/apitests/run-apitests.sh` | `qnx/tests-api/run-apitests.sh` | runs each case, saves `.out` |
| `/usr/local/bin/run-duktape-verification.sh` | `qnx/run-duktape-verification.sh` | master entry: smoke + API tests |

## Boot method (known-good from the phase-0 environment bring-up)

- Build the image with `~/qnx800`'s mkqnximage (QEMU x86_64 target),
  injecting the payload above into the image filesystem.
- Boot by loading the IFS directly — `qemu-system-x86_64 -kernel
  output/ifs.bin` plus the disk image — **not** by booting the disk
  (the QNX boot loader stalls that way in this environment).
- Guest RAM 1 GB; no KVM (TCG software emulation); serial console
  captured to `evidence/qemu-serial.log`.

## After boot

1. Log in on the console, run `/usr/local/bin/run-duktape-verification.sh`.
2. Save the full serial log to `evidence/qemu-serial.log`.
3. Retrieve `/tmp/duktape-apitest-results/*.out` (or re-derive them from
   the serial log) and run `qnx/tests-api/compare-apitests.sh` host-side
   for the pass/fail table.
4. Record results + any date/file-provider anomalies in BUILDLOG.md.
