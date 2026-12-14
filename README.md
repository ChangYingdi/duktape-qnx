# Duktape-QNX — Duktape 2.7.0 on QNX 8.0 (scriptable device layer)

Port of the [Duktape](https://duktape.org/) embeddable JavaScript engine
(ECMAScript E5/E5.1 with some E6/E7 features) to **QNX 8.0** (x86_64),
built with the QNX SDP 8.0 toolchain (`qcc`, GCC 12.2).

This repository is an original porting workspace created for the
QNX Global Hackathon (Open-Source Contribution & Ports track).
It is **not** a fork of the upstream project; the upstream sources are
referenced by URL and pinned by checksum (see below), and all
QNX-specific work lives in the `qnx/` directory as configuration,
build scripts, patches and port-layer extras. No line of the upstream
C engine sources is modified.

- **Porting notes** (decisions, patch catalogue, trade-offs): `PORTING.md`
- **Step-by-step codelab** (replay this port, or port your own library): `codelab/`
- **Raw build/verification trail**: `BUILDLOG.md`
- **Captured on-target evidence**: `evidence/`

## Upstream

| Item | Value |
|---|---|
| Project | Duktape |
| Upstream URL | https://github.com/svaarala/duktape |
| Release used | **2.7.0** (official source release) |
| Download URL | https://duktape.org/duktape-2.7.0.tar.xz |
| Tarball SHA-256 | `90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890` |
| License | MIT (see `LICENSE`, copied from the upstream release) |

## Layout

```
vendor/                 Pinned upstream release tarball (extracted tree is gitignored)
qnx/
  config/               genconfig option file for the QNX target
  generated/            duk_config.h generated for QNX + prepared sources
  patches/              Python-3 fixes for the upstream host tools (12)
  build.sh              One-shot build: patch, generate config, cross-compile
  Makefile              libduktape.a, the `duk` CLI, duk-fatal-test
  smoke/                On-target smoke suite
  tests-api/            Upstream C API test core subset (19 cases) + runners
  demo/                 Demo app: scriptable cold-chain controller (JS)
  extras/qnx-slog-fatal/  QNX slog2 fatal handler + proof harness
  run-duktape-verification.sh   Guest-side verification entry point
  run-phase3-demo.sh            Guest-side demo + fatal-proof entry point
recipe/duktape/         qnx-ports/build-files-style recipe
codelab/                Step-by-step porting tutorial
image/                  mkqnximage working dir for the QEMU verification image
evidence/               Captured serial logs and on-target results
build/                  Build outputs (not committed)
PORTING.md              Porting notes: decisions, patches, trade-offs
BUILDLOG.md             Step-by-step porting log: commands, errors, fixes
```

## Build from scratch (host)

Prerequisites: QNX SDP 8.0 installed (this project was developed against
`~/qnx800`), host Python 3, `patch`, `make`, `curl`.

```sh
# 1. Fetch the pinned upstream release into vendor/ (skip if present)
curl -sSL -o vendor/duktape-2.7.0.tar.xz https://duktape.org/duktape-2.7.0.tar.xz
echo "90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890  vendor/duktape-2.7.0.tar.xz" | sha256sum -c -

# 2. Cross-compile for QNX 8.0 x86_64
source ~/qnx800/qnxsdp-env.sh
./qnx/build.sh            # extract, apply qnx/patches, generate
                          # qnx/generated/duk_config.h, build build/libduktape.a
make -f qnx/Makefile all  # additionally builds build/duk (command-line tool)
make -f qnx/Makefile fatal-test   # builds build/duk-fatal-test (slog2 proof)
```

Target: QNX 8.0, `x86_64` (`qcc -Vgcc_ntox86_64`). All three artifacts
compile with zero errors and zero warnings. Alternatively, build and
install through the qnx-ports-style recipe: see `recipe/duktape/README.md`.

## Run on target (QEMU)

Prerequisites: `qemu-system-x86_64` on the host (8.2.2 used here; TCG
software emulation, no KVM required).

```sh
# 3. Build the verification image (payload: duk, smoke suite, API test
#    subset, demo app, fatal-test; verification auto-runs at boot)
./qnx/prepare-image.sh   # point snippet payload paths at this checkout (fresh clones only need it once)
cd image && mkqnximage --clean && cd ..
# (--clean is required: a plain rerun can miss snippet edits and report
# "Nothing to do". Per-machine image keys under image/local/misc_files/
# are generated locally and are intentionally not committed.)

# 4. Boot it, loading the IFS directly, serial console to a log file
qemu-system-x86_64 -m 1G -smp 2 -cpu max \
  -kernel image/output/ifs.bin \
  -drive file=image/output/disk-qemu,format=raw,if=ide \
  -object rng-random,filename=/dev/urandom,id=rng0 \
  -device virtio-rng-pci,rng=rng0 \
  -serial file:evidence/qemu-serial.log -display none
# Boot-to-verification-complete takes under a minute under TCG.
# Stop QEMU with Ctrl+C once the log shows "DUKTAPE PHASE3 AUTORUN DONE".
```

What runs at boot (via `image/local/snippets/post_start.custom`):

1. `/usr/local/bin/run-duktape-verification.sh` — smoke suite (REPL,
   version/env reporting `qnx`, arithmetic, array/JSON, dates,
   absolute- and relative-path script execution) plus the upstream
   C API test core subset.
2. `/usr/local/bin/run-phase3-demo.sh` — the demo app
   (`duk rules.js sensors.js controller.js`: a scriptable cold-chain
   controller; see `qnx/demo/`) and the slog2 fatal-handler proof
   (`duk-fatal-test`, expected to abort after logging
   `DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'`).

Guest-side, the same entry points can be re-run by hand at any time;
the runners take optional `[binary] [dir] [outdir]` arguments.

## Results (on target, QNX 8.0 under QEMU)

- Smoke suite: all checks `rc=0`; `Duktape.env` reports `qnx`;
  `Date.now()` returns the real wall clock; script files execute by
  absolute and relative path.
- Upstream C API test core subset: **19/19 PASS** (host-side diff
  against upstream expected outputs; `qnx/tests-api/compare-apitests.sh`).
- Demo app: full 24-tick control trace; all four actuators and the
  alarm path exercised (fan 4 ticks, heater 1, dehumidifier 1,
  alarm 4, 8 state changes).
- Fatal handler: fires on a forced out-of-memory, logs via slog2 +
  stderr, process aborts — where the upstream default handler would
  abort silently.
- Evidence: `evidence/qemu-serial.log` (phase-2 verification),
  `evidence/apitest-results/`, `evidence/qemu-serial-phase3.log` and
  `evidence/demo-output.txt` (phase-3 demo + fatal proof).

## Status

Complete port: cross-compile, on-target verification, demo
application, QNX slog2 fatal-handler integration, qnx-ports-style
recipe and codelab are all in place and validated on QNX 8.0 x86_64
under QEMU. Known limitations (documented in `PORTING.md`): the
amalgamation comes from the release's prepared sources because
upstream's `genbuiltins.py` needs a deeper Python-3 port than the
other host tools; only x86_64 is validated (aarch64 recipe directory
present but guarded off); the on-target test run is a core subset of
the upstream suites, honestly labelled as such.
