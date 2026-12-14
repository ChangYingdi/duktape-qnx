/*
 * fatal-test.c — on-target proof for the QNX slog2 fatal handler.
 *
 * Creates a Duktape heap with two port-layer choices wired in:
 *   - the fatal handler is duk_qnx_slog_fatal_handler()
 *     (qnx/extras/qnx-slog-fatal/), and
 *   - the allocator is a budgeting allocator with a hard cap, so an
 *     allocation-hungry script deterministically runs the heap out of
 *     memory — the canonical Duktape fatal condition.
 *
 * Expected on-target behaviour:
 *   stdout: "FATALTEST heap created (budget 262144 bytes), running allocation bomb"
 *   stderr: "DUKTAPE-FATAL (slog2+stderr): uncaught: 'alloc failed'" (via the handler)
 *   then the process aborts (shell reports a non-zero/abort status).
 * The same fatal with the built-in default handler would abort
 * silently — that contrast is the point of the port-layer handler.
 *
 * Why the bomb runs through duk_eval_string(), NOT duk_peval_string():
 * inside a protected call, an allocation failure is a *catchable*
 * error (Duktape raises "out of memory" and peval returns it). The
 * fatal handler is the path for errors that escape every protected
 * call — an unprotected eval whose allocator refuses is exactly
 * that. (Verified the hard way: the first version of this harness
 * used peval and the bomb "finished" with a caught error.)
 *
 * Exit path on the (unexpected) non-fatal route: prints
 * "FATALTEST ERROR: bomb finished without a fatal error" and exits 1.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "duktape.h"
#include "duk_qnx_fatal.h"

#define BUDGET_BYTES ((duk_size_t) 256 * 1024)

static duk_size_t budget_left = BUDGET_BYTES;

/* Budgeting allocator: every block carries its size in a header word
 * so realloc/free can keep the books (Duktape's allocator API does not
 * pass the old size to realloc). Header is one duk_size_t, which keeps
 * the returned pointer 8-byte aligned as Duktape requires.
 */
static void *budget_alloc(void *udata, duk_size_t size) {
	void *raw;
	(void) udata;
	if (size > budget_left) {
		return NULL;
	}
	raw = malloc((size_t) size + sizeof(duk_size_t));
	if (raw == NULL) {
		return NULL;
	}
	*(duk_size_t *) raw = size;
	budget_left -= size;
	return (void *) ((char *) raw + sizeof(duk_size_t));
}

static void *budget_realloc(void *udata, void *ptr, duk_size_t newsize) {
	void *raw, *newraw;
	duk_size_t oldsize;
	(void) udata;
	if (ptr == NULL) {
		return budget_alloc(udata, newsize);
	}
	raw = (void *) ((char *) ptr - sizeof(duk_size_t));
	oldsize = *(duk_size_t *) raw;
	if (newsize > oldsize && (newsize - oldsize) > budget_left) {
		return NULL;
	}
	newraw = realloc(raw, (size_t) newsize + sizeof(duk_size_t));
	if (newraw == NULL) {
		return NULL;
	}
	budget_left = budget_left + oldsize - newsize;
	*(duk_size_t *) newraw = newsize;
	return (void *) ((char *) newraw + sizeof(duk_size_t));
}

static void budget_free(void *udata, void *ptr) {
	void *raw;
	(void) udata;
	if (ptr == NULL) {
		return;
	}
	raw = (void *) ((char *) ptr - sizeof(duk_size_t));
	budget_left += *(duk_size_t *) raw;
	free(raw);
}

int main(int argc, char *argv[]) {
	duk_context *ctx;
	(void) argc; (void) argv;

	ctx = duk_create_heap(budget_alloc, budget_realloc, budget_free,
	                      NULL, duk_qnx_slog_fatal_handler);
	if (ctx == NULL) {
		fprintf(stderr, "FATALTEST ERROR: duk_create_heap failed\n");
		return 1;
	}
	printf("FATALTEST heap created (budget %lu bytes), "
	       "running allocation bomb\n", (unsigned long) BUDGET_BYTES);
	fflush(stdout);

	/* Allocation bomb: a string that doubles forever. The budgeting
	 * allocator refuses once the cap is hit, and because this eval
	 * is unprotected the resulting error escapes to the fatal
	 * handler (see header comment). This call therefore never
	 * returns.
	 */
	duk_eval_string(ctx,
		"var s = 'x'; var a = []; while (true) { s = s + s; a.push(s); }");

	fprintf(stderr, "FATALTEST ERROR: bomb finished without a fatal error\n");
	duk_destroy_heap(ctx);
	return 1;
}
