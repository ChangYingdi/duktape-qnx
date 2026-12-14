# Repository root of the Duktape QNX port (this recipe lives in
# <repo>/recipe/duktape/). MUST be captured before any include below:
# afterwards MAKEFILE_LIST no longer ends with this file.
REPO_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))../..)

ifndef QCONFIG
QCONFIG=qconfig.mk
endif
include $(QCONFIG)

include $(MKFILES_ROOT)/qmacros.mk

NAME=duktape

# The build itself is delegated to the repository's verified build
# machinery (qnx/build.sh + qnx/Makefile): it applies the Python-3
# host-tool patches, generates duk_config.h for the QNX platform
# with the official genconfig.py, and cross-compiles with qcc.
# See PORTING.md for the full story.

#where to install duktape:
#$(INSTALL_ROOT_$(OS)) is pointing to $QNX_TARGET
#by default, unless it was manually re-routed to
#a staging area by setting both INSTALL_ROOT_nto
#and USE_INSTALL_ROOT
DUKTAPE_INSTALL_ROOT ?= $(INSTALL_ROOT_$(OS))

#A prefix path to use **on the target**. This is
#different from INSTALL_ROOT, which refers to a
#installation destination **on the host machine**.
#This prefix path may be exposed to the source code,
#the linker, or package discovery config files (.pc,
#CMake config modules, etc.). Default is /usr/local
PREFIX ?= /usr/local

# This port is validated on x86_64 only (built and run on target).
# The engine is portable C and the config generator carries the
# aarch64 data, but no aarch64 build has been produced or run by
# this project, so other CPUs stop with an explicit message instead
# of silently producing an unvalidated artifact. (The guard is on
# CPU, not CPUVARDIR: CPUVARDIR is x86_64-o under the recursive
# build but plain x86_64 when the variant Makefile is invoked
# directly.)
ifeq ($(CPU),x86_64)
DUKTAPE_VARIANT_OK = 1
endif

#override 'all' target to bypass the default QNX build system
ALL_DEPENDENCIES = duktape_all
.PHONY: duktape_all install check clean

include $(MKFILES_ROOT)/qtargets.mk

ifndef NO_TARGET_OVERRIDE
duktape_all:
ifdef DUKTAPE_VARIANT_OK
	cd $(REPO_ROOT) && ./qnx/build.sh
	$(MAKE) -f $(REPO_ROOT)/qnx/Makefile all
else
	@echo "duktape recipe: CPU '$(CPU)' is not validated by this port (x86_64 only); stopping."; exit 1
endif

install: duktape_all
ifdef DUKTAPE_VARIANT_OK
	install -d $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib
	install -d $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin
	install -d $(DUKTAPE_INSTALL_ROOT)/$(PREFIX)/include
	install -m 644 $(REPO_ROOT)/build/libduktape.a $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/
	install -m 755 $(REPO_ROOT)/build/duk $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/
	install -m 644 $(REPO_ROOT)/qnx/generated/duktape.h $(DUKTAPE_INSTALL_ROOT)/$(PREFIX)/include/
	install -m 644 $(REPO_ROOT)/qnx/generated/duk_config.h $(DUKTAPE_INSTALL_ROOT)/$(PREFIX)/include/
endif

# On-target tests are driven from the port repository (QEMU image
# with an auto-running verification suite); this target only points
# at the instructions.
check:
	@echo "Run the on-target verification from the port repository:"
	@echo "  cd $(REPO_ROOT) && follow README.md, 'Run on target (QEMU)'."
	@echo "Guest entry point: /usr/local/bin/run-duktape-verification.sh"

clean iclean spotless:
	$(MAKE) -f $(REPO_ROOT)/qnx/Makefile clean

cuninstall uninstall:
	rm -f $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/lib/libduktape.a
	rm -f $(DUKTAPE_INSTALL_ROOT)/$(CPUVARDIR)/$(PREFIX)/bin/duk
	rm -f $(DUKTAPE_INSTALL_ROOT)/$(PREFIX)/include/duktape.h
	rm -f $(DUKTAPE_INSTALL_ROOT)/$(PREFIX)/include/duk_config.h

endif
