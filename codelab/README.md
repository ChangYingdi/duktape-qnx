# Codelab: Port a C library to QNX 8.0 — with Duktape as the worked example

**What you will do.** Take a portable C library that has never been
built for QNX — here, the Duktape embeddable JavaScript engine — and
carry it all the way: generate a target-specific configuration,
cross-compile it with the QNX SDP, boot it in a QEMU target, run its
own test suite on the target, and prove a QNX-specific integration
(system logging) works. Every step names the general technique first
and then shows the Duktape instance of it, so you can replay the same
path with your own library.

**Time.** About half a day of wall-clock time, most of it reading;
the builds themselves take minutes. On-target steps run under QEMU
software emulation (TCG), so target-side test runs are the slow part.

**Prerequisites.**

- A Linux host (this codelab was developed on Ubuntu 24.04).
- QNX SDP 8.0 installed (this project used `~/qnx800`) with a valid
  license, and QEMU (`qemu-system-x86_64`, 8.2.2 here).
- Host Python 3, `git`, `curl`, `patch`, `make`, a host C compiler.
- This repository checked out; commands below run from its root
  unless noted.

**Conventions.** Commands are copy-pasteable. "Checkpoint" lines tell
you what you should observe before moving on — if you don't, stop
and fix that step first; porting errors compound silently.

---

## Step 0 — Before writing code: prove the port doesn't already exist

A port that already exists upstream is wasted work and, in a
hackathon, a duplicate. Check three places: the official
qnx-ports/build-files recipe tree, the qnx-ports GitHub
organisation, and any large community porting efforts for your
edition.

```sh
git clone --depth 1 https://github.com/qnx-ports/build-files.git
grep -ri "duktape" build-files/        # no matches
curl "https://api.github.com/orgs/qnx-ports/repos?per_page=100&page=1" \
  | grep -i duk                        # no matches (repeat for page=2,3,4)
```

*Technique:* full-text search, not just directory names — recipes
sometimes mention a library as a dependency. Record what you checked
and when (this project: `BUILDLOG.md` Step 0).

**Checkpoint:** you can name the sources you searched and the date.

## Step 1 — Pin the upstream release

Never port a moving target. Download one release, record its URL and
checksum, and keep the tree pristine forever — all your work will
live outside it.

```sh
mkdir -p vendor && cd vendor
curl -sSL -O https://duktape.org/duktape-2.7.0.tar.xz
sha256sum duktape-2.7.0.tar.xz
# 90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890
cd .. && tar --no-same-owner -xJf vendor/duktape-2.7.0.tar.xz -C vendor
```

*Technique:* the checksum goes in the README. Anyone reproducing
your port starts from bit-identical sources.

**Checkpoint:** `sha256sum` output matches the value above.

## Step 2 — Survey the library's configuration surface

Every portable library has a configuration story: autoconf options,
CMake flags, a generated header, feature macros. Find it *before*
compiling, and find out whether the upstream already knows your
platform. Duktape generates a `duk_config.h` with its own tooling,
and — the pleasant surprise — ships a QNX platform template
(`config/platforms/platform_qnx.h.in`) written in the QNX 6.5 era.

```sh
ls vendor/duktape-2.7.0/config/platforms/ | grep -i qnx
ls vendor/duktape-2.7.0/tools/        # configure.py, genconfig.py, ...
```

*Technique:* an existing-but-old platform template is the common
case in real ports. Treat it as a hypothesis ("the libc surface it
assumes still exists") that your on-target tests must later prove or
refute — not as a guarantee.

**Checkpoint:** you can say how your library is configured and
whether a QNX template exists.

## Step 3 — Make the host tools run (expect a fight)

Duktape's tools target Python 2; the host has Python 3.12. The
general shape of this step, whatever your library: run the tool, read
the *first* error, fix exactly that, repeat — and keep every fix as a
numbered patch file against a scratch copy, never against your
pristine tree.

```sh
mkdir -p build && cp -r vendor/duktape-2.7.0 build/vendor-work
# ... iterate: run tool, hit error, patch, record ...
ls qnx/patches/
# 0001-configure.py-python3-bytes-regex.patch   ...   0012-...patch
```

This project needed 12 small patches (bytes/str discipline,
`has_key`, `yaml.load` without a Loader, true-division sites that
must stay integral). One site behind a function call was mangled by
an automated transform and repaired by hand — **review generated
patches by eye**.

Know when to stop: Duktape's `genbuiltins.py` is built on the
Python-2 byte-string model end to end, and a subtly wrong generated
table would still compile. The port therefore generates only the
target-specific artifact with the official tools and takes the
amalgamated sources from the release's prepared drop-in set — a
documented upstream integration path. *Technique:* a port may
legitimately route around a hostile host tool if the detour is
upstream-supported, pinned to the same version, and written down.

**Checkpoint:** `qnx/patches/` holds one patch per fix, each with a
single reason to exist.

## Step 4 — Generate the target configuration

```sh
source ~/qnx800/qnxsdp-env.sh
python3 build/vendor-work/tools/scan_used_stridx_bidx.py \
    build/vendor-work/src-input/*.c build/vendor-work/src-input/*.h \
    build/vendor-work/src-input/*.h.in \
    > build/duk_used_stridx_bidx_defs.json
python3 build/vendor-work/tools/genconfig.py \
    --output qnx/generated/duk_config.h \
    --output-active-options qnx/generated/duk_config_active_options.json \
    --git-commit external --git-describe external --git-branch external \
    --used-stridx-metadata build/duk_used_stridx_bidx_defs.json \
    --metadata build/vendor-work/config \
    --platform qnx --compiler gcc --architecture x64 \
    --option-file qnx/config/qnx-x86_64.yaml \
    duk-config-header
grep -E 'DUK_F_QNX|DUK_USE_OS_STRING|DUK_USE_BYTEORDER' qnx/generated/duk_config.h
```

Start with **zero configuration overrides** (the option file is an
empty mapping). Every override you add later is then a deliberate,
documented porting decision.

**Checkpoint:** the generated header sets `DUK_F_QNX`,
`DUK_USE_OS_STRING "qnx"`, and the byte order matching your target
(`1`, little-endian, for x86_64).

## Step 5 — Cross-compile

```sh
./qnx/build.sh             # steps 0–4: extract, patch, generate, compile, archive
make -f qnx/Makefile all   # additionally builds the `duk` CLI
file build/duk             # ELF 64-bit LSB pie executable, x86-64
```

`qcc -Vgcc_ntox86_64 -O2 -std=c99 -Wall` compiles the amalgamation
with **zero errors and zero warnings**. That is the moment to be
suspicious, not celebratory: compiling only proves the 6.5-era
header assumptions still *parse* under QNX 8.0. Behaviour is a
target-side question (Step 7).

**Checkpoint:** `build/libduktape.a` and `build/duk` exist and are
ELF64 x86-64.

## Step 6 — Build a bootable target image with your payload

Use the SDP's `mkqnximage` from the repository's `image/` working
directory (QEMU x86_64 target, 1 GB RAM, TZ UTC0). The payload is
declared in `image/local/snippets/`:

- `ifs_files.custom` — small files into the IFS: the `duk` binary,
  test scripts, demo app, runner scripts.
- `data_files.custom` — big payloads into the data partition (the
  IFS is capped at 20 MB and the stock IFS already uses ~11 MB);
  an IFS symlink keeps the guest paths uniform.
- `post_start.custom` — auto-run the verification at boot, so no
  interactive login is needed and the serial console is the single
  evidence channel.

```sh
./qnx/prepare-image.sh   # point snippet payload paths at this checkout (fresh clones only need it once)
cd image && mkqnximage --clean && cd ..
# --clean matters: a plain rerun can miss snippet edits ("Nothing to do")
```

**Checkpoint:** `image/output/ifs.bin` and `image/output/disk-qemu`
exist and the build exits 0.

## Step 7 — Boot and run the library's own tests on target

Boot by loading the IFS directly (in this environment the disk-boot
path stalls; `-kernel` does not):

```sh
qemu-system-x86_64 -m 1G -smp 2 -cpu max \
  -kernel image/output/ifs.bin \
  -drive file=image/output/disk-qemu,format=raw,if=ide \
  -object rng-random,filename=/dev/urandom,id=rng0 \
  -device virtio-rng-pci,rng=rng0 \
  -serial file:evidence/qemu-serial.log -display none
```

The boot auto-runs `/usr/local/bin/run-duktape-verification.sh`:

- a smoke suite (REPL over piped stdin, version/env, arithmetic,
  arrays/JSON, dates, script execution by absolute *and* relative
  path), and
- a core subset (19 cases) of the upstream C API test suite, built
  the upstream way and diffed host-side against upstream's expected
  outputs: **19/19 PASS**.

Two investigations from this step are worth replaying mentally,
because they are the two classic porting traps:

1. **"The date looks wrong"** — `Date.now()`, ISO rendering and the
   timezone offset were probed explicitly and are all correct on
   QNX 8.0; the 6.5-era provider assumptions hold. Verdict by probe,
   not by hope.
2. **"A test doesn't even build"** — `test-eval-file` references
   `duk_eval_file()`, removed upstream in 2.0.0; the case carries an
   upstream skip marker. Not every red test is your bug: check the
   upstream changelog and the test's own metadata before touching
   your port. (And when your *comparison harness* disagrees with the
   target — here, expected-output extraction and a 35-line preamble
   shifting error line numbers — suspect the harness first.)

**Checkpoint:** serial log contains `DUKTAPE AUTORUN DONE`, the
smoke lines all show `rc=0`, and the host-side comparison summary
says 19 passed / 0 failed.

## Step 8 — Add one QNX-specific integration, and prove it

A port that only compiles is a commodity. Pick one place where the
library meets the OS and do it the QNX way. Here: fatal-error
handling. Duktape's default fatal handler aborts *silently*; on a
headless device that is unacceptable, so the port ships
`qnx/extras/qnx-slog-fatal/duk_qnx_fatal.c` — a per-heap fatal
handler (`duk_create_heap(..., duk_qnx_slog_fatal_handler)`) that
reports through `slogf()` to slogger2 and mirrors to stderr before
aborting. The design trade-off (per-heap API vs the
`DUK_USE_FATAL_HANDLER` config macro, and why the macro lost) is
written up in `PORTING.md` §5.

Prove it with a deterministic failure — a budgeting allocator capped
at 256 KiB and an allocation bomb. One subtlety the harness pins
down: inside a *protected* call (`duk_peval_*`) an allocation
failure is a catchable error, not a fatal; the bomb must run through
unprotected `duk_eval_string()` so the error escapes to the fatal
handler.

```sh
make -f qnx/Makefile fatal-test    # build/duk-fatal-test, add to image, reboot
# guest console:
#   FATALTEST heap created (budget 262144 bytes), running allocation bomb
#   DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'
#   FATALTEST RESULT: PASS (handler fired, process aborted)
```

**Checkpoint:** the handler's marker line, not a silent death.

## Step 9 — Give the port a product story: a demo application

Judges (and users) reward a working scenario over a test log. The
demo (`qnx/demo/`) is a scriptable cold-chain controller: behaviour
ships as a JSON rules blob + a JS control loop on top of the ported
engine — change the script in the field, no firmware rebuild. A
deterministic simulated sensor feed (seeded PRNG, an injected
compressor fault) makes the output byte-for-byte reproducible:

```sh
# on target:
/usr/local/bin/duk /usr/local/share/duktape/demo/rules.js \
    /usr/local/share/duktape/demo/sensors.js \
    /usr/local/share/duktape/demo/controller.js
```

**Checkpoint:** the trace shows actuator state changes, an alarm
raised and cleared during the fault window, and a closing
`STATUS_JSON` line.

## Step 10 — Package it like a port, not a homework folder

- A **qnx-ports-style recipe** (`recipe/duktape/`: top `Makefile`,
  `common.mk`, per-CPU variant directories) that builds and installs
  through the standard recursive build — and refuses, loudly, to
  build CPU variants you have not validated.
- **Docs that name their evidence**: README (build/run), PORTING.md
  (decisions and trade-offs), BUILDLOG.md (the raw command/error/fix
  trail), `evidence/` (captured target logs).
- **A license file at the repository root** and the upstream project
  referenced by URL — never vendored history, never a fork.

## Troubleshooting table

| Symptom | Likely cause | Fix |
|---|---|---|
| Host tool dies with `TypeError: cannot use a string pattern on a bytes-like object` | Python-2-era tool under Python 3 | Patch the tool (Step 3); keep patches numbered |
| `yaml.load()` raises `TypeError: load() missing Loader` | PyYAML ≥ 6 | Pass `Loader=SafeLoader` in the patch |
| Generated header has wrong byte order / OS string | Wrong `--platform`/`--architecture` for genconfig | Regenerate (Step 4); grep the three defines |
| Image build succeeds but payload missing on target | IFS 20 MB cap silently exceeded, or file listed in the wrong snippet | Split payload: small → IFS, large → data partition + symlink (Step 6) |
| Guest boots but nothing auto-runs | `post_start.custom` not picked up, or filesystem not yet mounted at that stage | post_startup is the last stage — verify the snippet is in `image/local/snippets/` and rebuild |
| A test fails to build with undefined `duk_eval_file` | Upstream removed the API in 2.0.0; test is upstream-skipped | Drop the case, record why (Step 7) |
| Expected-output diff on exactly one numeric field | Your comparison harness, not the engine | Check extraction rules (all `/*===*/` blocks) and preamble line shifts |
| Process dies with no message at all | Default fatal handler (silent abort) | Wire the slog2 handler (Step 8) |

## What to try next

- Run the *full* upstream JS test corpus on target (budget the TCG
  time, or run it on real hardware).
- Build the aarch64 variant and validate it the same way; then lift
  the recipe's x86_64-only guard.
- Submit the recipe to qnx-ports/build-files and the Python-3 tool
  fixes upstream — a port that ends in two PRs is worth more than a
  port that ends in a zip file.
