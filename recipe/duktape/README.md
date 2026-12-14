# duktape

Port of the [Duktape](https://duktape.org/) embeddable JavaScript
engine (release **2.7.0**) to QNX 8.0, in qnx-ports/build-files
recipe layout. This recipe lives inside the port repository and
delegates the build to the repository's verified machinery
(`qnx/build.sh` + `qnx/Makefile`): apply the Python-3 host-tool
patches, generate `duk_config.h` for the QNX platform with the
official `genconfig.py`, cross-compile with `qcc`. The full porting
story — patch catalogue, on-target validation, trade-offs — is in
the repository's `PORTING.md`.

**NOTE**: QNX ports are only supported from a Linux host operating system

**Validated variant: `nto-x86_64-o` only** (built and run on target
under QEMU). The `nto-aarch64-le` variant directory is present for
layout completeness; its build stops with an explicit
"not validated" message rather than producing an unrun artifact.

# Compile the port for QNX on an Ubuntu host

Pre-requisite: QNX SDP 8.0 installed and a checkout of the port
repository (the upstream tarball is pinned by SHA-256 in the repo's
README and fetched into `vendor/` as documented there).

```bash
# Source your SDP
source ~/qnx800/qnxsdp-env.sh

# Build and install duktape (installs into $QNX_TARGET by default;
# set INSTALL_ROOT_nto + USE_INSTALL_ROOT to stage elsewhere)
make -C <port-repo>/recipe/duktape/nto-x86_64-o install
```

Installed files:

| File | Destination |
|---|---|
| `libduktape.a` | `$(CPUVARDIR)/usr/local/lib/` |
| `duk` (command-line tool) | `$(CPUVARDIR)/usr/local/bin/` |
| `duktape.h`, `duk_config.h` | `usr/local/include/` |

# How to run tests

On-target verification is driven from the port repository: build
the QEMU verification image (it auto-runs the suite at boot) as
described in the repository README, section "Run on target (QEMU)".
The guest entry point is `/usr/local/bin/run-duktape-verification.sh`
(smoke suite + upstream C API test core subset, 19/19 PASS on
QNX 8.0), plus the demo app (`qnx/demo/`) and the slog2
fatal-handler proof (`build/duk-fatal-test`). Captured evidence
lives in the repository's `evidence/` directory.
