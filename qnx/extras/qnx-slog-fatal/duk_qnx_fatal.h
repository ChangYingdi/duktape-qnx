/*
 * duk_qnx_fatal.h — QNX slog2 fatal-error handler for Duktape.
 *
 * Part of the Duktape → QNX 8.0 port layer (qnx/extras/qnx-slog-fatal/).
 *
 * Duktape 2.x lets the embedder supply a per-heap fatal handler via
 * duk_create_heap(). If none is supplied, the built-in default handler
 * aborts *silently* — no message anywhere — which on a headless QNX
 * device means an unexplained process death. This header declares a
 * handler with the exact duk_fatal_function signature that reports the
 * fatal error to the QNX system logger (slogger2, via slogf()) and to
 * stderr before aborting.
 *
 * Usage:
 *   #include "duk_qnx_fatal.h"
 *   ctx = duk_create_heap(NULL, NULL, NULL, NULL,
 *                         duk_qnx_slog_fatal_handler);
 * or pass it anywhere a duk_fatal_function is accepted. See
 * PORTING.md, "Fatal-error handling", for why the port uses the
 * per-heap API instead of the DUK_USE_FATAL_HANDLER config macro.
 */
#ifndef DUK_QNX_FATAL_H_INCLUDED
#define DUK_QNX_FATAL_H_INCLUDED

#include "duktape.h"

#ifdef __cplusplus
extern "C" {
#endif

/* duk_fatal_function: void (void *udata, const char *msg). Never returns. */
void duk_qnx_slog_fatal_handler(void *udata, const char *msg);

#ifdef __cplusplus
}
#endif

#endif /* DUK_QNX_FATAL_H_INCLUDED */
