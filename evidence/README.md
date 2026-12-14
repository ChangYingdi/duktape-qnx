# evidence/

On-target verification evidence for the Duktape QNX 8.0 port.
Phase-2 files captured 2026-12-01 (CST) from the phase-2 QEMU run;
phase-3 files from the phase-3 QEMU run later the same day. See the
BUILDLOG.md "Phase 2 closing" and "Phase 3" entries for method and
verdicts.

## Phase 2 — verification

- `qemu-serial.log` — full serial console capture of the guest boot
  plus the auto-run of `/usr/local/bin/run-duktape-verification.sh`
  (smoke suite + API test subset). Verification section:
  lines 23–693 (`DUKTAPE AUTORUN START` → `DUKTAPE AUTORUN DONE`).
- `apitest-results/` — per-case `.out` files reconstructed from the
  serial log (the guest runner prints each result file to the
  console), plus `compare-summary.txt`: the host-side
  `qnx/tests-api/compare-apitests.sh` verdict —
  **19 passed, 0 failed, 0 missing**.

Headline results: smoke suite all rc=0 (REPL, version/env reporting
`qnx`, arithmetic, array/JSON, dates, absolute- and relative-path
script execution); `Date.now()` returns the real wall clock;
`test-get-now` passes. Date/time provider and file loading — the
two phase-1 flagged risk points — both behave correctly on
QNX 8.0 with no port-layer changes.

## Phase 3 — demo app + slog2 fatal handler

- `qemu-serial-phase3.log` — full serial capture of a single boot
  that re-ran the phase-2 verification (lines 23–693, no failures)
  and then the phase-3 auto-run (lines 694–751,
  `DUKTAPE PHASE3 AUTORUN START` → `DONE`):
  the demo app and the fatal-handler proof.
- `demo-output.txt` — the demo section extracted from the log:
  `duk rules.js sensors.js controller.js` on target, rc=0,
  `Duktape.env` reporting `qnx`; full 24-tick cold-chain control
  trace with all four actuators and the alarm path exercised
  (fan 4 ticks, heater 1, dehumidifier 1, alarm 4, 8 state changes,
  max temp 13.9 °C during the injected compressor fault) and the
  closing `STATUS_JSON` line.
- `fatal-test-output.txt` — the fatal-handler section extracted
  from the log: `duk-fatal-test` creates a heap with the QNX slog2
  handler and a 256 KiB budgeting allocator, runs an allocation
  bomb through unprotected eval, and the handler fires —
  `DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'`,
  `Abort (core dumped)`, rc=134, **FATALTEST RESULT: PASS**.
  (With the upstream default handler the same death is silent.)
