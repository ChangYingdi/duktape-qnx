/*
 * duk_qnx_fatal.c — QNX slog2 fatal-error handler for Duktape.
 *
 * Behaviour, in order:
 *   1. slogf() the fatal message at _SLOG_ERROR severity under an
 *      application slog code, so it lands in the slogger2 ring buffer
 *      and is visible on the target with `slog2info` (or in a slog2
 *      dump captured for field diagnostics).
 *   2. Mirror the same line to stderr, so the message is also visible
 *      on a serial console during development — slogger2 alone would
 *      hide it from anyone just watching the console.
 *   3. abort(). A Duktape fatal handler must not return (the engine
 *      calls it for unrecoverable conditions such as allocation
 *      failure inside a protected call); aborting matches the
 *      built-in default handler's contract and lets the QNX process
 *      manager / dumper collect the corpse.
 *
 * The slog major code 0x4455 is an arbitrary application-private code
 * chosen for this port ("DU" in ASCII); embedders integrating this
 * file should pick a code inside their own allocation.
 */
#include <stdio.h>
#include <stdlib.h>
#include <sys/slog.h>

#include "duk_qnx_fatal.h"

#define DUK_QNX_SLOG_CODE _SLOG_SETCODE(0x4455, 0)

void duk_qnx_slog_fatal_handler(void *udata, const char *msg) {
	(void) udata;
	if (msg == NULL) {
		msg = "NULL";
	}
	slogf(DUK_QNX_SLOG_CODE, _SLOG_ERROR,
	      "duktape fatal error: %s", msg);
	fprintf(stderr, "DUKTAPE-FATAL (slog2+stderr): %s\n", msg);
	fflush(stderr);
	abort();
}
