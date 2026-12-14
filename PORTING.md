# PORTING.md — Duktape 2.7.0 on QNX 8.0: porting notes

This document describes what it took to port the Duktape embeddable
JavaScript engine to QNX 8.0 (x86_64, `qcc` / GCC 12.2 from SDP 8.0):
what was changed and why, how the build works, which upstream
behaviours were re-validated on the target, and the trade-offs that
were made deliberately. The step-by-step command/error/fix record is
in `BUILDLOG.md`; this file is the curated summary.

## 1. Upstream baseline

| Item | Value |
|---|---|
| Project | Duktape (https://github.com/svaarala/duktape) |
| Version | **2.7.0**, official source release tarball |
| Download | https://duktape.org/duktape-2.7.0.tar.xz |
| SHA-256 | `90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890` |
| License | MIT |
| Dependencies | none (single amalgamated `duktape.c` / `duktape.h`) |

The upstream tree is kept pristine in `vendor/`. Everything QNX-side
lives under `qnx/`: configuration, a generated header, patches against
the upstream *host tools*, build scripts, tests and extras. No line of
the upstream C engine sources was modified — every fix below is in
host tooling, configuration, or port-layer additions. That is a
deliberate property of this port: the engine that runs on QNX is
bit-for-bit the engine upstream shipped, configured for the platform.

Prior-art check (2026-11-30, details in `BUILDLOG.md` Step 0): no
Duktape port exists in qnx-ports/build-files (152 recipe dirs,
full-text search), the qnx-ports GitHub org (382 repos), or the two
large same-edition batch-porting projects (qnx-porter, PortPilot).

## 2. Build path

```
vendor tarball ──extract──► build/vendor-work/  (scratch copy)
                              │  qnx/patches/*.patch applied
                              ▼
              tools/scan_used_stridx_bidx.py ──► used stridx/bidx defs
              tools/genconfig.py --platform qnx --compiler gcc
                                 --architecture x64
                                 --option-file qnx/config/qnx-x86_64.yaml
                              ▼
              qnx/generated/duk_config.h   (QNX-specific, generated)
              qnx/generated/duktape.c/.h   (release's prepared drop-in set)
                              ▼
              qcc -Vgcc_ntox86_64 ──► build/libduktape.a
                                  └─► build/duk            (CLI tool)
                                  └─► build/duk-fatal-test (slog2 proof)
```

One command reproduces all of it: `source ~/qnx800/qnxsdp-env.sh &&
./qnx/build.sh && make -f qnx/Makefile all`. Full from-scratch steps,
including the QEMU image build and boot, are in `README.md`.

The generated config reports exactly what a QNX embedder wants to
see: `DUK_F_QNX` set, `DUK_USE_OS_STRING "qnx"` (the on-target smoke
run prints `Duktape.env = ll u nl p2 a8 x64 qnx gcc`),
`DUK_USE_BYTEORDER 1` (little-endian, correct for x86_64). The option
file `qnx/config/qnx-x86_64.yaml` intentionally carries **no engine
overrides** in this round: the port starts from upstream's QNX
platform defaults so that every later deviation is a deliberate,
documented decision rather than an accident of the first build.

## 3. Patch catalogue

All patches live in `qnx/patches/`, are numbered in application
order, and are applied by `qnx/build.sh` to a scratch copy of the
release — `vendor/` is never touched. **Every patch is against the
upstream host tools (Python), none against the C engine.** Root
cause, one line: Duktape 2.7.0's host tools target Python 2; the
build host has Python 3.12 only.

| # | File | Fix |
|---|---|---|
| 0001 | `tools/configure.py` | str regex applied to a bytes read → bytes pattern |
| 0002 | `tools/configure.py` | bytes/str mix in the C-comment writer and replace helper |
| 0003 | `tools/configure.py` | decode subprocess stdout/stderr once, at the source |
| 0004 | `tools/scan_used_stridx_bidx.py` | decode scanned sources as UTF-8/replace |
| 0005 | `tools/genconfig.py` | py3 shim (`unicode`/`long`/`xrange`/`unichr`/`cmp`), `has_key`→`in`, `yaml.load(..., SafeLoader)`, `sorted(d.keys())`, text-mode IO |
| 0006 | `tools/genbuiltins.py` | same shim class + `except ... as e` + `functools.cmp_to_key` (see limitation below) |
| 0007 | `tools/dukutil.py` | shim + true-division sites (`nbits / 8`, string-hash step) forced back to integer division |
| 0008 | `tools/combine_src.py` | shim / `has_key` / py2 print |
| 0009 | `tools/extract_chars.py` | shim / `has_key` / `sort(cmp=)` |
| 0010 | `tools/extract_caseconv.py` | shim / `has_key` / bytes-vs-str reads |
| 0011 | `tools/prepare_unicode_data.py` | shim / UnicodeData read as bytes |
| 0012 | `tools/configure.py` | temp YAML/txt/prologue files to text mode; decode LICENSE/AUTHORS lines |

One patch site (in 0006) sits behind a function call —
`metadata_lookup_object(...).has_key('native')` — and was mangled by
the automated transform and repaired by hand. Lesson recorded in the
build log: generated patches are reviewed by eye before being
trusted.

### Known limitation: no full source regeneration

With all 12 patches applied, `tools/configure.py` runs through
scanning and **does generate `duk_config.h` and `duktape.h`**, then
dies inside `genbuiltins.py` at `val['bytes'].decode('hex')`.
`genbuiltins.py` is built on the Python-2 byte-string model end to
end (hex codecs, `ord()` over byte indexes, joins over indexed
bytes); porting it *safely* — the generated built-in tables and
string hashes must match the C side exactly, and a subtly wrong table
would still compile — is a project of its own.

Decision: generate the target-specific artifact (`duk_config.h`)
with the official tools (the exact `genconfig.py` invocation
`configure.py` itself forwards to), and take the amalgamated
`duktape.c` / `duktape.h` from the release's prepared `src/` drop-in
set — the integration path upstream documents for embedders. Same
version, produced by upstream's own release process. The limitation
is about *regenerating* the amalgamation from `src-input/`, not
about the correctness of what ships.

## 4. What was re-validated on the target (QNX 8.0, QEMU)

The QNX platform support upstream wrote targets QNX 6.5-era headers.
It compiles cleanly against QNX 8.0 (`qcc -O2 -std=c99 -Wall`, zero
errors, zero warnings), but three behaviours were flagged in phase 1
as "compiles ≠ behaves" and were proven on the target in phase 2
(full method and logs: `BUILDLOG.md`, `evidence/`):

- **Date/time provider — behaves correctly, no change needed.**
  `Date.now()` returns the real wall clock with millisecond
  resolution; `new Date(0).toISOString()` is exact; UTC getters are
  correct; `getTimezoneOffset()` is 0, consistent with the image's
  configured TZ (UTC0). The C-side probe (`test-get-now`) passes.
  The 6.5-era assumptions in the generated config hold on 8.0.
- **File loading — works, and the one scary test failure was
  upstream's, not the port's.** `duk` executes script files by
  absolute path and by relative path from a foreign cwd; the REPL
  works over piped stdin. The upstream API case `test-eval-file`
  fails to *build* because `duk_eval_file()` & friends were removed
  in Duktape 2.0.0 (the case itself carries an upstream
  `{"skip": true}` marker): in Duktape 2.x, file IO is deliberately
  embedder-side (read the file, eval the string), which is exactly
  what the command-line tool does with stdio. No config change is
  needed — or possible.
- **Engine correctness — upstream C API test core subset, 19/19
  PASS on target.** 19 cases selected from upstream `tests/api/`
  (284 in the 2.7.0 tag) covering eval, call/pcall, compile, concat,
  base64, buffers, property definition, errors, getters, type
  checks, JSON and the time provider, built the upstream way and
  diffed against upstream's expected outputs. The first comparison
  showed 16/19; all three diffs were comparison-harness artifacts
  (expected-output extraction must concatenate *all* `/*===*/`
  blocks per case, and `test-error` line numbers shift by the
  35-line test preamble) — the harness was fixed, the engine was
  never wrong. Fixes and rationale: `qnx/tests-api/extract-expected.sh`.

## 5. Fatal-error handling: the slog2 decision

**Question.** When a Duktape heap hits an unrecoverable condition
(canonical case: allocation failure), the engine calls a fatal
handler and the process dies. Duktape 2.7.0 offers two integration
points:

1. **Per-heap handler** — `duk_create_heap(alloc, realloc, free,
   udata, fatal_handler)` takes a `duk_fatal_function`
   (`void (*)(void *udata, const char *msg)`). Heaps created with
   `NULL` (including via `duk_create_heap_default()`, which the
   upstream `duk` CLI uses) fall back to the built-in default
   handler, which **aborts silently — no message anywhere**
   (the upstream source says so in as many words).
2. **Config macro** — defining `DUK_USE_FATAL_HANDLER(udata, msg)`
   in `duk_config.h` makes the *default* handler call out to
   embedder code. `genconfig.py` actively recommends enabling it.

**Decision: adopt (1), reject (2) for the shipped config, and ship
the handler as a port-layer extra.**

- Port-layer extra `qnx/extras/qnx-slog-fatal/` provides
  `duk_qnx_slog_fatal_handler()` with the exact `duk_fatal_function`
  signature. It reports the message via `slogf()` at `_SLOG_ERROR`
  (→ slogger2 ring buffer, retrievable with `slog2info`), mirrors it
  to stderr for console-driven development, then `abort()`s —
  matching the default handler's must-not-return contract.
- Why not the config macro: the macro expands *inside* the
  amalgamation, so it needs the handler's declaration visible there.
  Our `duk_config.h` is machine-generated by the official tools and
  regenerated on every build; hand-editing it (or smuggling a
  declaration through the option file) would break the config's
  "generated, reproducible, no hand edits" property for a benefit
  the per-heap API already provides. The macro also only changes the
  *default* handler — any embedder who passes their own handler is
  unaffected either way, so nothing is lost by keeping the shipped
  config upstream-default.
- Why not leave the default: on a headless QNX device, a silent
  abort is a field-diagnostics dead end. Routing the one line an
  embedder cannot afford to lose into the system logger is the
  QNX-idiomatic behaviour, and it costs one small file.
- **Proof, not just prose:** `qnx/extras/qnx-slog-fatal/fatal-test.c`
  builds `build/duk-fatal-test`, which creates a heap with the QNX
  handler and a budgeting allocator capped at 256 KiB, then runs an
  allocation bomb. On target the handler fires
  (`DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'`) and the process
  aborts; the runner `run-fatal-test.sh` treats exactly that as PASS.
  Captured output: `evidence/qemu-serial-phase3.log` (phase-3 run),
  with the fatal section extracted to `evidence/fatal-test-output.txt`.
- One mechanism detail the proof harness pins down, because
  embedders get it wrong: an allocation failure *inside* a protected
  call (`duk_peval_*`) is a **catchable error**, not a fatal — the
  fatal handler is only for errors that escape every protected call.
  The harness therefore runs its bomb through unprotected
  `duk_eval_string()`. Its first version used peval and "passed" the
  bomb straight back as a caught error; that failure is recorded in
  the phase-3 build log entry, because it is exactly the kind of
  thing a porter should know about this API.

Scope note: the upstream `duk` CLI keeps upstream behaviour (it
creates its heap the upstream way); the handler is for embedders of
`libduktape.a`, which is the port's actual deliverable.

## 6. Demo application

`qnx/demo/` — a scriptable cold-chain storage controller, the
"device scripting" scenario this port exists for: the device
behaviour ships as data + script (a JSON rules blob and a JS control
loop) that can be replaced in the field without recompiling or
reflashing firmware — the C side never changes.

- `rules.js` — the rules as a JSON string (thresholds for fan,
  heater, dehumidifier, vibration/temperature alarms), parsed at
  runtime with `JSON.parse`.
- `sensors.js` — a deterministic simulated sensor feed (seeded PRNG;
  24 hourly ticks, two door openings, a compressor fault injected at
  tick 17), so the demo output is byte-for-byte reproducible.
- `controller.js` — the control loop: per tick it evaluates the
  rules, drives four actuators, logs state changes and alarms, and
  finishes with a summary plus a one-line `STATUS_JSON` report of
  the shape a real unit would send upstream.

Runs on target with the ported CLI:
`duk rules.js sensors.js controller.js`. On-target output is in
`evidence/` (phase-3 serial log + extracted `demo-output.txt`); all
four actuators and the alarm path are exercised (fan 4 ticks, heater
1, dehumidifier 1, alarm 4, 8 state changes, max temp 13.9 °C during
the injected fault).

## 7. Deliberate trade-offs and non-goals

- **Prepared amalgamation instead of regenerated sources** — see
  §3. Accepted because the prepared set is upstream's own release
  output for the same version; revisited only if a from-`src-input`
  regeneration becomes necessary.
- **No linenoise in the CLI** — upstream's `Makefile.cmdline` recipe
  is followed minus linenoise, so the REPL uses plain stdio line
  input. Right default on QNX (no extra dependency, works over a
  serial console, which is how the target is driven here).
- **x86_64 only, validated.** The recipe directory is structured for
  the usual qnx-ports CPU variants, but only `nto-x86_64-o` has been
  built and run. aarch64 is expected to work (the engine is portable
  C and the config generator has the data) but is **not claimed**.
- **Test subset, honestly labelled.** The API subset (19 cases) and
  the smoke suite run on target; the full upstream JS test corpus
  does not (TCG emulation speed). Reports say "core subset", never
  "full suite".
- **Image payload split.** The QEMU IFS is capped at 20 MB and the
  stock IFS is already ~11 MB, so the 9.1 MB API subset ships in the
  image's data partition behind an IFS symlink. A packaging detail
  of the verification image, not a property of the port.

## 8. Repository map (port-layer files)

```
qnx/config/qnx-x86_64.yaml        genconfig option file (no overrides, by design)
qnx/generated/                    generated duk_config.h + prepared sources
qnx/patches/0001..0012            Python-3 fixes for the upstream host tools
qnx/build.sh                      one-shot: patch, generate config, cross-compile
qnx/Makefile                      libduktape.a, duk, duk-fatal-test
qnx/smoke/                        on-target smoke suite (version/arith/JSON/date/REPL/files)
qnx/tests-api/                    upstream API core subset: cases, expected, runners
qnx/demo/                         demo app: rules.js, sensors.js, controller.js, run-demo.sh
qnx/extras/qnx-slog-fatal/        slog2 fatal handler + fatal-test harness + runner
qnx/run-duktape-verification.sh   guest-side master verification entry point
recipe/duktape/                   qnx-ports/build-files-style recipe (see its README)
codelab/                          step-by-step porting tutorial (Best Codelab entry)
image/                            mkqnximage working dir for the verification image
evidence/                         captured on-target logs and result files
```
