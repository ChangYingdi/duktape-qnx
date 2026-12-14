# Duktape for QNX 8.0 x86_64 — port-layer Makefile.
# Prerequisite: source ~/qnx800/qnxsdp-env.sh (provides qcc and ntox86_64-* tools).
# Normally driven by qnx/build.sh; `make -f qnx/Makefile all` after config generation works too.

ROOT    := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
DUK     := $(ROOT)/vendor/duktape-2.7.0
GEN     := $(ROOT)/qnx/generated
BUILD   := $(ROOT)/build

QCC     := qcc -Vgcc_ntox86_64
AR      := ntox86_64-ar
RANLIB  := ntox86_64-ranlib
CCOPTS  := -O2 -std=c99 -Wall -fstrict-aliasing -fomit-frame-pointer
CCOPTS  += -I$(GEN)

all: $(BUILD)/libduktape.a $(BUILD)/duk

$(BUILD)/duktape.o: $(GEN)/duktape.c $(GEN)/duk_config.h
	@mkdir -p $(BUILD)
	$(QCC) $(CCOPTS) -c $< -o $@

$(BUILD)/libduktape.a: $(BUILD)/duktape.o
	$(AR) rcs $@ $<
	$(RANLIB) $@

# duk command-line tool: mirrors upstream Makefile.cmdline (no linenoise,
# so the REPL falls back to plain stdio line input — the right default on QNX).
CMDLINE_SOURCES := $(DUK)/examples/cmdline/duk_cmdline.c \
	$(DUK)/extras/print-alert/duk_print_alert.c \
	$(DUK)/extras/console/duk_console.c \
	$(DUK)/extras/logging/duk_logging.c \
	$(DUK)/extras/module-duktape/duk_module_duktape.c
CMDLINE_OPTS := $(CCOPTS) \
	-I$(DUK)/examples/cmdline -I$(DUK)/extras/print-alert \
	-I$(DUK)/extras/console -I$(DUK)/extras/logging \
	-I$(DUK)/extras/module-duktape \
	-DDUK_CMDLINE_PRINTALERT_SUPPORT -DDUK_CMDLINE_CONSOLE_SUPPORT \
	-DDUK_CMDLINE_LOGGING_SUPPORT -DDUK_CMDLINE_MODULE_SUPPORT

$(BUILD)/duk: $(GEN)/duktape.c $(CMDLINE_SOURCES)
	@mkdir -p $(BUILD)
	$(QCC) $(CMDLINE_OPTS) -o $@ $(GEN)/duktape.c $(CMDLINE_SOURCES) -lm

# duk-fatal-test: proof binary for the QNX slog2 fatal handler
# (qnx/extras/qnx-slog-fatal/). Uses the standard generated duktape.c —
# the handler is wired in per-heap via duk_create_heap(), no special
# config. See PORTING.md, "Fatal-error handling".
FATAL_DIR := $(ROOT)/qnx/extras/qnx-slog-fatal
$(BUILD)/duk-fatal-test: $(GEN)/duktape.c $(FATAL_DIR)/fatal-test.c $(FATAL_DIR)/duk_qnx_fatal.c $(FATAL_DIR)/duk_qnx_fatal.h
	@mkdir -p $(BUILD)
	$(QCC) $(CCOPTS) -I$(FATAL_DIR) -o $@ $(GEN)/duktape.c $(FATAL_DIR)/fatal-test.c $(FATAL_DIR)/duk_qnx_fatal.c -lm

fatal-test: $(BUILD)/duk-fatal-test

clean:
	rm -rf $(BUILD)

.PHONY: all clean fatal-test
