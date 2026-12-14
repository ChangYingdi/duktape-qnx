# BUILDLOG — Duktape → QNX 8.0 port

All dates CST (UTC+8). Commands are copy-pasteable from the repo root
unless noted. Errors are quoted verbatim; each fix names the file changed.

---

## 2026-11-30 · Step 0 — Prior-art check: is Duktape already ported to QNX?

Checked three sources before writing any code. **Result: no existing
Duktape port found in any of them.**

### 0.1 Official qnx-ports/build-files (full clone, incl. n–z sections)

```sh
git clone --depth 1 https://github.com/qnx-ports/build-files.git   # HEAD 44f0371, 2026-11-26
ls ports/ | wc -l        # 152 port recipe directories
grep -ri "duktape" .     # no matches (file names or content)
find . -iname "*duk*"    # no matches
```

- d-section in full: `dlt-daemon`, `dnsmasq`, `dump1090` — no duktape.
- Side finding: candidate B from PLAN.md is dead twice over — `zstd`
  exists both here (`ports/zstd`) and in qnx-porter's list (below).

### 0.2 qnx-ports GitHub organisation (repo list)

```sh
curl "https://api.github.com/orgs/qnx-ports/repos?per_page=100&page={1,2}"
# 382 repositories; grep -i duk → NONE
```

### 0.3 Same-edition batch porting projects

- **qnx-porter** (The Good Engineers, 61 libraries, results table on
  https://pypi.org/project/qnx-porter/ read in full): BLAKE3, Micro-CDR,
  benchmark, c-ares, cJSON, can-utils, capstone, cglm, cmark, cmocka,
  expat, flac, flatcc, fmt, googletest, inih, jansson, json-c, kissfft,
  libcbor, libccd, libcoap, libconfig, libdeflate, libevent, libgpiod,
  libjpeg-turbo, libmodbus, libogg, libpng, libsamplerate, libsodium,
  libsrtp, libtommath, libuv, libwebsockets, libxml2, libyaml, lz4,
  mbedtls, miniz, mosquitto, msgpack-c, nanopb, nng, open62541, opus,
  paho.mqtt.c, pcre2, pugixml, spdlog, sqlite, tinycbor, tinyxml2,
  tomlplusplus, wolfssl, xxHash, yaml-cpp, yyjson, zlib, zstd.
  **No duktape.**
- **PortPilot** (23 libraries, list on its Devpost page): backward-cpp,
  check, civetweb, cmocka, Cyclone DDS, fmt, GoogleTest, json-c,
  libarchive, libcbor, libcoap, libzmq, Mbed TLS, msgpack-c, nng,
  open62541, OSQP, Paho MQTT C, ruckig, spdlog, uriparser, wolfSSL,
  yaml-cpp. **No duktape.**

Conclusion: proceed with Duktape.

---

## 2026-11-30 · Step 1 — Workspace + pinned upstream source

```sh
mkdir duktape-port && cd duktape-port && git init -b main
curl -sSL -O https://duktape.org/duktape-2.7.0.tar.xz     # into vendor/
sha256sum duktape-2.7.0.tar.xz
# 90f8d2fa8b5567c6899830ddef2c03f3c27960b11aca222fa17aa7ac613c2890  (1,026,524 bytes)
md5sum duktape-2.7.0.tar.xz
# b3200b02ab80125b694bae887d7c1ca6
tar --no-same-owner -xJf duktape-2.7.0.tar.xz   # plain tar fails on chown in this sandbox; content identical
```

- Version chosen: **2.7.0**, the current stable upstream release.
- Notes on the release tree (relevant to the port):
  - `src/` ships a ready-made combined `duktape.c/.h` + a pre-generated
    `duk_config.h`. That header already contains QNX platform detection
    (`__QNX__` → `DUK_F_QNX`, `DUK_USE_OS_STRING "qnx"`), but it was
    written against QNX 6.5-era headers — details to re-validate on 8.0.
  - `tools/configure.py` + `config/` can generate a tailored
    `duk_config.h`; `config/platforms/platform_qnx.h.in` exists, and
    `--platform qnx --compiler gcc --architecture x64` is the intended
    combination for this target. `configure.py` runs under host
    Python 3.12 (only SyntaxWarnings from genconfig.py).
  - `examples/cmdline/duk_cmdline.c` + root `Makefile.cmdline` are the
    upstream recipe for the `duk` command-line tool.

---

## 2026-11-30 · Step 2 — Generating duk_config.h: the Python-2 toolchain problem

The one real blocker of this round: **Duktape 2.7.0's host tools target
Python 2; this host has Python 3.12 only.** `tools/configure.py` fails
immediately, and each tool it drives fails in turn. All fixes are kept
as numbered patches in `qnx/patches/` and applied by `qnx/build.sh` to
a scratch copy (`build/vendor-work/`); `vendor/` stays pristine.

Error → fix ledger (verbatim errors, in the order hit):

1. `configure.py`: `TypeError: cannot use a string pattern on a bytes-like object`
   in `get_duk_version` (str regex vs `'rb'` read).
   → `0001`: make the regex a bytes pattern.
2. `configure.py`: `TypeError: a bytes-like object is required, not 'str'`
   in `copy_and_cquote`; same class in `copy_and_replace`.
   → `0002`: bytes literals for the C-comment writer; normalise
   str/bytes on both sides of the replace.
3. `configure.py`: `TypeError: write() argument must be str, not bytes`
   in `exec_get_stdout` (subprocess output is bytes in py3).
   → `0003`: decode subprocess stdout/stderr once, at the source; the
   one caller writing the result to a file switches that file to text mode.
4. `scan_used_stridx_bidx.py`: same str-regex-on-bytes error.
   → `0004`: decode scanned sources as UTF-8/replace.
5. `genconfig.py`: `NameError: name 'unicode' is not defined`, 23×
   `dict.has_key`, `yaml.load()` without Loader (PyYAML 6),
   `dict_keys.sort()`, snippet files read as bytes, `cstr_encode`
   py2 str/unicode model.
   → `0005`: py3 compat shim (`unicode=str, long=int, xrange=range,
   unichr=chr, cmp`), `has_key` → `in`, `yaml.load(..., SafeLoader)`,
   `sorted(d.keys())`, text-mode file IO, bytes→str decode at the two
   spots that mix models.
6. `genbuiltins.py`: same shim/`has_key`/yaml issues, plus
   `except Exception, e:` (py2 syntax) and `sort(cmp=...)`.
   → `0006`: shim + fixes + `except ... as e` + `functools.cmp_to_key`.
   NOTE: one `has_key` site sits behind a function call
   (`metadata_lookup_object(...).has_key('native')`); the automated
   transform mangled it and it was repaired by hand — check generated
   patches by eye before trusting them.
7. `dukutil.py`: shim issues + true-division: `nbits / 8` and the
   string-hash `(skip * (res % 256)) / 256` must stay integral.
   → `0007`: shim + `//` at both sites.
8. `combine_src.py`, `extract_chars.py`, `extract_caseconv.py`,
   `prepare_unicode_data.py`: shim/`has_key`/`sort(cmp=)`/py2 `print`
   statements/UnicodeData read as bytes.
   → `0008`–`0011`.
9. `configure.py` round 2: temp YAML/txt/prologue/meta files written
   as `'wb'` but fed str; LICENSE/AUTHORS lines (bytes) joined into a
   str prologue.
   → `0012`: text mode for those files; decode prologue lines.

Also ours, not upstream's: a comment-only option YAML parses to `None`
and `genconfig.py` doesn't guard it — `qnx/config/qnx-x86_64.yaml` now
ends with an explicit `{}`.

### Where the full configure.py still stops (known limitation)

With all 12 patches applied, `configure.py` gets through scanning and
**successfully generates `duk_config.h` and `duktape.h`**, then dies in
`genbuiltins.py` at:

```
File "tools/genbuiltins.py", line 1872, in gen_ramobj_initdata_for_props
    val = val['bytes'].decode('hex')
AttributeError: 'str' object has no attribute 'decode'
```

`genbuiltins.py` is built on the Python-2 byte-string model end to end
(hex codecs, `ord()` over byte indexes, `''.join` over indexed bytes,
`isinstance(x, unicode)` branch semantics after
`recursive_strings_to_bytes`). Porting it *safely* — generated built-in
tables and string hashes must match the C side exactly — is a project
of its own, and a subtly wrong table would still compile. Decision for
this round:

- `duk_config.h` (the target-specific artifact) **is** generated with
  the official tools: `qnx/build.sh` runs `tools/scan_used_stridx_bidx.py`
  + `tools/genconfig.py` with exactly the arguments `configure.py`
  forwards (`--platform qnx --compiler gcc --architecture x64`).
  Sanity of the output: `DUK_F_QNX` set, `DUK_USE_OS_STRING "qnx"`,
  `DUK_USE_BYTEORDER 1` (little-endian, correct for x86_64).
- The amalgamated `duktape.c` / `duktape.h` are taken from the
  release's prepared `src/` drop-in set — the integration path upstream
  documents for embedders (custom `duk_config.h` + prepared sources).
  Same version (2.7.0), generated by upstream's own release process.

Revisit if/when a full from-`src-input` regeneration is needed.

---

## 2026-11-30 · Step 3 — Cross-compile for QNX 8.0 x86_64

```sh
source ~/qnx800/qnxsdp-env.sh
./qnx/build.sh          # steps 0–4: extract, patch, scan, genconfig, qcc, ar
make -f qnx/Makefile all
```

Results (first attempt, no source changes needed):

- `qcc -Vgcc_ntox86_64 -O2 -std=c99` compiles the amalgamation with
  the generated config **with zero errors and zero warnings**.
  The QNX platform support upstream wrote for QNX 6.5-era headers
  (`platform_qnx.h.in`) still matches QNX 8.0's libc surface for
  everything the core engine touches. Runtime behaviour of the
  date/time and file providers is a separate question — that is the
  on-target phase, not this one.
- `build/duktape.o` — ELF64, little-endian, x86-64, REL (verified with
  `ntox86_64-readelf -h`); `build/libduktape.a` — 688,526 bytes.
- `build/duk` (command-line tool, upstream `Makefile.cmdline` recipe
  ported to `qnx/Makefile`: cmdline + print-alert + console + logging
  + module-duktape extras, no linenoise so the REPL uses plain stdio)
  — ELF64 PIE, x86-64, 512,392 bytes, also warning-free.

### Host-side sanity of the same sources

The QNX binaries can't run on this Linux host, so the engine logic was
validated host-side with the release's prepared sources (default
config) and a small C harness (`duk_peval_string`):

```
EVAL OK: 3                                    (1 + 2)
EVAL OK: 1,4,9                                (array map/join)
EVAL OK: number                               (typeof Date.now())
EVAL OK: true                                 (Date.now() > 0)
EVAL OK: {"os":"qnx","n":42}                  (JSON.stringify)
```

(First harness attempt aborted: it called `print()`, which is *not* a
core Duktape builtin — it comes from the cmdline print-alert extra.
Harness bug, not an engine bug; the peval-based harness above is the
corrected one.)

### Not done yet / next

- **On-target run in QEMU**: no QSTI image is installed in `~/qnx800`
  (no `images/` directory), so there is nothing to boot yet. Next
  phase per PLAN.md (12-03 slot): build a QEMU image with
  `mkqnximage`, add `duk` + test scripts, boot under TCG and capture
  the smoke run (version output, REPL, script file execution).
- Upstream C API test suite + JS test corpus on target (PLAN 12-04).
- `DUK_USE_FATAL_HANDLER` recommended-option warning from genconfig:
  decide during the demo-app phase (a QNX-appropriate fatal handler
  that logs via slog2 is a plausible port-layer addition).
- Full `configure.py` regeneration from `src-input`: blocked on the
  genbuiltins Python-2 byte-string port described in Step 2.

---

## 2026-12-01 · Phase 2 — On-target QEMU run: payload ready, image build blocked on an execution-risk check

### Blocker (read this first)

Phase 2's first step was to inspect the SDP's mkqnximage tooling. The
`cat` of `~/qnx800/host/common/mkqnximage/qemu/runimage` (plus the
mkqnximage directory listing) **failed the agent environment's
execution-risk check**: the tooling is downloaded code whose scripts
run during ordinary processing, and the standing instruction is to not
run it without the user being asked in plain words first. Per that
instruction this phase did **not** run `mkqnximage`, `runimage`, or
any SDP image-build step, and did not boot QEMU.

**Needed to unblock:** an explicit go-ahead from the user to run the
QNX SDP 8.0 image pipeline (`mkqnximage` under `~/qnx800`) and boot
the resulting image in QEMU. (Context for whoever asks: the SDP itself
was installed under the user's own myQNX license on 2026-11-30, and
the same mkqnximage flow already produced a verified boot that day;
this is a fresh confirmation for a new run, not a new tool.)

Everything that does not depend on the image was completed, so the
boot run is now a single step: build image with the payload below,
boot with `-kernel output/ifs.bin` + disk image (1 GB RAM, TCG),
run `/usr/local/bin/run-duktape-verification.sh`, capture the serial
log into `evidence/`.

### Prepared payload (all built and staged)

- **Smoke suite** (`qnx/smoke/`): `01-version.js` (Duktape.version/env),
  `02-arith.js`, `03-array-json.js`, `04-date.js` (the date/time
  provider probe: Date.now() > 0, epoch + fixed-date ISO strings,
  getTimezoneOffset), plus `run-smoke.sh`, which also covers REPL over
  piped stdin and script-file execution by absolute *and* relative
  path (the file-loading probe — see the test-eval-file note below).
- **API test core subset** (`qnx/tests-api/`): 20 cases selected from
  upstream `tests/api/` (v2.7.0 tag, 284 available) covering eval,
  call/pcall, compile, concat, base64, buffers, def-prop, errors,
  getters, check-type, JSON, and `test-get-now` (the C-side time
  provider probe). Built the upstream way — `api_test_preamble.h`
  (upstream runtests' API_TEST_HEADER) + case + `api_test_main.c`
  (upstream api_testcase_main.c equivalent) + the port's generated
  duktape.c — via `qnx/tests-api/build-apitests.sh`.
  **Result: 19/19 subset cases cross-compile clean** for QNX x86_64
  (ELF64 PIE, `/usr/lib/ldqnx-64.so.2`); expected outputs extracted to
  `qnx/tests-api/expected/`; on-target runner `run-apitests.sh` and
  host-side differ `compare-apitests.sh` are in place. On-target pass
  rate is therefore still **unknown — pending the boot**.
- **Guest integration**: `qnx/run-duktape-verification.sh` (master
  script: smoke + API tests, console-logged), `qnx/image-plan.md`
  (guest paths for every payload file), `evidence/README.md`
  (placeholder stating what will land there and why it is empty).

### Finding: test-eval-file is not a port bug (upstream-skipped)

The one build failure was `test-eval-file`: undefined references to
`duk_eval_file` / `duk_peval_file` etc. Root cause is upstream, not
the port: those file-IO API calls were **removed in Duktape 2.0.0**
(`config-options/DUK_USE_FILE_IO.yaml`: "removed: 2.0.0"; the symbols
exist nowhere in the 2.7.0 sources), and the test case itself carries
an upstream `/*--- { "skip": true } ---*/` marker. Disposition: case
removed from the subset (19 cases remain), reason recorded here.
Consequence for the port's file-loading story: in Duktape 2.x, file
loading is deliberately embedder-side (read the file, eval the
string) — exactly what the `duk` cmdline does with stdio — so the
smoke suite's script-execution checks are the correct on-target probe,
and no config change is needed or possible here.

### Still open after the boot run

- Date/time provider behaviour on target (probes staged, unproven).
- API subset on-target pass rate (binaries staged, unproven).
- Phase 3 per PLAN.md: demo app ("device scripting" scenario),
  PORTING.md / README build-run docs, qnx-ports-style recipe dir,
  codelab, GitHub remote repo + Devpost submission (browser steps,
  out of scope for this phase as instructed).


---

## 2026-12-01 · Phase 2 closing — on-target QEMU run: all green

Authorization: the user explicitly approved running the `~/qnx800`
SDP 8.0 image pipeline (mkqnximage + QEMU) on 2026-12-01 00:24 CST —
the same pipeline as the phase-0 verified boot; reruns of this
pipeline need no fresh confirmation.

### Image build (this repo's `image/` working dir)

- `image/local/` overlay reuses the phase-0 imgtest options verbatim
  (type=qemu, arch=x86_64, RAM 1G, CPU 2, TZ UTC0). `mkqnximage`
  build clean, exit 0.
- Payload placement: the IFS is capped at `[image=20m]` and the stock
  IFS is already 10.9 MB, so the payload was split —
  `ifs_files.custom` carries the small items in the IFS (`duk`,
  smoke scripts, master verification script; `ifs.bin` grew to
  11,381,924 bytes), and `data_files.custom` puts the 9.1 MB API
  subset in the data partition, with an IFS symlink
  `/usr/local/lib/duktape/apitests -> /data/usr/local/lib/duktape/apitests`
  so the guest paths from `image-plan.md` hold verbatim.
- `post_start.custom` auto-runs
  `/usr/local/bin/run-duktape-verification.sh` at boot (post_startup
  is the last startup stage, after all filesystems are mounted), so
  no interactive guest login is needed; the serial console is the
  evidence channel.

### Boot

```sh
qemu-system-x86_64 -m 1G -smp 2 -cpu max \
  -kernel output/ifs.bin \
  -drive file=output/disk-qemu,format=raw,if=ide \
  -object rng-random,filename=/dev/urandom,id=rng0 \
  -device virtio-rng-pci,rng=rng0 \
  -serial file:evidence/qemu-serial.log -display none
```

Boot → verification complete in under a minute of wall time (TCG).
Stock-image quirks observed, unrelated to the payload: networking
not started (no NIC device was provided, by design), and sshd
printed `Memory fault (core dumped)` during startup — before any
payload code ran; the verification ran afterwards without issue.
Not investigated; outside the port's scope.

### Smoke suite — all rc=0 (serial log lines 23–70)

- REPL over piped stdin: banner `Duktape 2.7.0`, `REPL_OK 42`. ✓
- 01-version: `Duktape.version=20700`,
  `Duktape.env=ll u nl p2 a8 x64 qnx gcc` — the configured OS string
  reports "qnx". ✓
- 02-arith, 03-array-json: every line correct, incl. float
  formatting and JSON round-trip. ✓
- 04-date: see the date/time verdict below. ✓
- Script-file execution by absolute path **and** by relative path
  from a different cwd. ✓

### API test core subset — 19/19 PASS

Host-side diff of the on-target outputs against the upstream
expected blocks (`evidence/apitest-results/`, `compare-summary.txt`):
**19 passed, 0 failed, 0 missing.** The first comparison run showed
16/19; the three "failures" were comparison-harness artifacts, not
engine behaviour, and are fixed in the harness:

1. `test-buffer-to-string`, `test-get-string`: the phase-2 first cut
   of `expected/` captured only the *first* `/*=== ... ===*/` block
   of each case; upstream compares against the concatenation of
   *all* blocks (6 and 2 blocks respectively). The guest output was
   a correct superset. Fixed by `qnx/tests-api/extract-expected.sh`,
   which regenerates every expected file with the all-blocks rule.
2. `test-error`: every `lineNumber` differed by exactly **+35** —
   the line count of `api_test_preamble.h`, which
   `build-apitests.sh` prepends to the case file. The engine reports
   line numbers of the assembled translation unit correctly;
   upstream's expected values assume the case file's own numbering.
   `extract-expected.sh` applies the documented +35 shift to
   `test-error.expected` only.

### Date/time provider — phase-1 risk point CLOSED

- `Date.now()` returned 1796056138649 during the run — the real
  wall clock (2026-11-30 16:28 UTC, matching the host), with
  working millisecond resolution.
- `new Date(0).toISOString()` → `1970-01-01T00:00:00.000Z`; the
  fixed 2024-01-01 date renders exactly; UTC getters correct.
- `getTimezoneOffset()` → 0, consistent with the image's configured
  TZ (UTC0): correct behaviour, not a provider bug.
- C side: `test-get-now` passes (`duk_get_now()` in [2010, 2030)).

Conclusion: the QNX 6.5-era date/time provider assumptions baked
into the generated `duk_config.h` hold on QNX 8.0. No port-layer
change needed.

### File loading — CLOSED

`duk` loads and executes script files by absolute path and by
relative path from a foreign cwd, and the REPL works over piped
stdin. (Duktape 2.x file IO is embedder-side stdio by design — see
the test-eval-file note above — and the cmdline's stdio path works
on QNX unmodified.)

### Still open (Phase 3, per PLAN.md)

- Demo app ("device scripting" scenario), PORTING.md / README
  build-and-run docs, qnx-ports-style recipe dir, codelab.
- Decide the `DUK_USE_FATAL_HANDLER` → slog2 question there.
- GitHub remote repo + Devpost submission (browser steps; not part
  of this phase).

---

## 2026-12-01 · Phase 3 — demo app, slog2 fatal handler, docs, recipe, codelab

### Environment note (read first)

This session's VM had been restarted/replaced since phase 2:
`qemu-system-x86_64` (a system package, installed in phase 0) was
gone, and the runtime's OS-intent replay was holding the apt lock
with a long `apt-get update`. After the replay's update finished,
QEMU was reinstalled from the Ubuntu archive — the identical build
as phases 0/2 (`1:8.2.2+ds-0ubuntu1.18`). No other environment
changes; the SDP in `~/qnx800` (home directory) was untouched.

### Demo app — scriptable cold-chain controller (`qnx/demo/`)

- `rules.js`: rules as a JSON string (fan/heater/dehumidifier/alarm
  thresholds), parsed at runtime with `JSON.parse` — the part that
  would ship over the wire on a real device; firmware never changes.
- `sensors.js`: deterministic simulated feed (seeded LCG, 24 hourly
  ticks, door openings at ticks 6/18, compressor fault injected at
  ticks 17–20). Same output on every platform, byte for byte.
- `controller.js`: control loop — per tick it evaluates the rules,
  drives four actuators, logs state changes and alarms, ends with a
  summary + one-line `STATUS_JSON` report.
- Feed tuning note: the first cut never exercised the heater (min
  temp 2.5 °C vs the 2.0 °C threshold). The drift baseline was
  lowered (5.0 → 4.6, amplitude 2.5 → 2.7) so the heater fires for
  exactly one tick — a demo in which one actuator never moves is a
  demo with a hole in it.
- Host pre-check with a host-built `duk` (same upstream sources):
  full trace correct before the image was ever rebuilt.
- On target: rc=0, `Duktape.env` reports `qnx`; fan 4 ticks,
  heater 1, dehumidifier 1, alarm 4 (ticks 17–20, the fault window),
  8 state changes, max temp 13.9 °C. Evidence:
  `evidence/qemu-serial-phase3.log` lines 694–751,
  `evidence/demo-output.txt`.

### Fatal-error handling — the slog2 decision, implemented and proven

Full reasoning in `PORTING.md` §5. Summary: Duktape 2.7.0 offers a
per-heap fatal handler (`duk_create_heap(..., duk_fatal_function)`)
and the `DUK_USE_FATAL_HANDLER` config macro. **Adopted: per-heap.
Rejected: the config macro** (it expands inside the amalgamation
and would require hand-editing the machine-generated
`duk_config.h`, breaking its reproducibility; it also only changes
the *default* handler). The upstream default handler aborts
*silently* — unacceptable on a headless device.

- Port extra `qnx/extras/qnx-slog-fatal/`: `duk_qnx_fatal.c/.h`
  provides `duk_qnx_slog_fatal_handler()` — `slogf()` at
  `_SLOG_ERROR` under an application slog code (→ slogger2), mirror
  to stderr, then `abort()`. `fatal-test.c` builds
  `build/duk-fatal-test` (new `qnx/Makefile` target; cross-compiles
  warning-free, ELF64 x86-64 PIE).
- **First on-target run FAILED, instructively:** the harness ran
  its allocation bomb through `duk_peval_string()`, and the bomb
  "finished" — inside a protected call, an allocation failure is a
  *catchable* error in Duktape, not a fatal. The fatal handler is
  only for errors that escape every protected call. Fix: run the
  bomb through unprotected `duk_eval_string()`. The mechanism was
  verified on the host first (handler fired, SIGABRT, rc=134),
  then on target.
- On target after the fix: `FATALTEST heap created (budget 262144
  bytes)`, `DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'`,
  `Abort (core dumped)`, rc=134, **FATALTEST RESULT: PASS**.
  Evidence: `evidence/fatal-test-output.txt`.
- Doc correction that came with it: the fatal message is
  `uncaught: 'alloc failed'`, not the "out of memory" wording the
  docs originally anticipated; PORTING.md / README / codelab were
  aligned to the observed string.

### Image + boot

- Payload added to the IFS (`ifs_files.custom`): `duk-fatal-test`,
  `run-phase3-demo.sh`, demo scripts, fatal runner.
  `post_start.custom` now auto-runs phase 2 verification, then
  phase 3 (`qnx/run-phase3-demo.sh`). IFS grew 11,381,924 →
  11,818,524 bytes (cap 20 MB, still comfortable).
- `mkqnximage` quirk recorded: a plain rerun said "Nothing to do"
  after the snippet edits (its change detection missed them);
  `mkqnximage --clean` is the reliable rebuild and is what the
  README now documents.
- One boot ran everything: phase-2 verification section identical
  in shape to phase 2 (no FAIL anywhere in the 756-line log),
  then the phase-3 section. Boot → all autoruns complete well
  inside the 200 s timeout window under TCG.

### Docs, recipe, codelab

- `PORTING.md` (new): baseline + checksums, build path, the
  12-patch catalogue with reasons, the genbuiltins limitation and
  the prepared-sources decision, phase-2 on-target verdicts, the
  slog2 decision (§5), trade-offs, repository map.
- `README.md` (rewritten): full from-scratch reproduction — fetch
  + checksum, host build (incl. `fatal-test` target), image build,
  the exact QEMU boot command, what auto-runs, results summary.
- `recipe/duktape/` (new): qnx-ports/build-files-style recipe
  (top Makefile with the standard QRECURSE boilerplate, `common.mk`,
  `nto-x86_64-o/` + `nto-aarch64-le/` variant Makefiles,
  `patches/README.md`). `common.mk` delegates to the repo's verified
  `qnx/build.sh` machinery and installs lib/CLI/headers into the
  staging root. **Build-verified for real**: `make -C
  recipe/duktape/nto-x86_64-o install` (with the SDP's
  qconfig/qmacros/qtargets) ran the full rebuild and installed the
  canonical layout. The aarch64 variant stops with an explicit
  "not validated" error — the guard is on `CPU`, because
  `CPUVARDIR` is `x86_64-o` under the recursive build but plain
  `x86_64` on direct variant invocation (found by testing, not by
  reading). Two more test-found fixes are in the recipe's comments:
  `REPO_ROOT` must be captured before common.mk's first include
  (MAKEFILE_LIST moves on), which is why it sits at the very top.
- `codelab/README.md` (new): "Port a C library to QNX 8.0" —
  10 steps, general technique first, Duktape instance second,
  checkpoints per step, troubleshooting table. This is the
  Best-Codelab bonus entry.

### Still open after phase 3

- GitHub public repo + Devpost submission (browser steps, owned by
  the main line; not part of this phase).
- Demo video (< 3 min, YouTube) — needs the user, per PLAN.md.
- Optional, if time allows before 2026-12-16 03:00 CST: full
  upstream JS test corpus on target; aarch64 build + validation;
  upstream / qnx-ports PRs (Python-3 tool fixes; the recipe).
