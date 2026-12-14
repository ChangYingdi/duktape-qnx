/* Preamble prepended to each upstream API test case before compilation.
 *
 * Content is the API_TEST_HEADER used by upstream's runtests/runtests.js
 * (Duktape project, MIT license) so that the test cases build unmodified:
 * it provides the standard includes and the TEST_SAFE_CALL / TEST_PCALL
 * macros the cases rely on. Kept as a separate file here instead of a
 * string inside a JS runner; semantics are identical.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <limits.h>  /* INT_MIN, INT_MAX */
#include "duktape.h"

#define  TEST_SAFE_CALL(func)  do { \
		duk_ret_t _rc; \
		printf("*** %s (duk_safe_call)\n", #func); \
		fflush(stdout); \
		_rc = duk_safe_call(ctx, (func), NULL, 0 /*nargs*/, 1 /*nrets*/); \
		printf("==> rc=%d, result='%s'\n", (int) _rc, duk_safe_to_string(ctx, -1)); \
		fflush(stdout); \
		duk_pop(ctx); \
	} while (0)

#define  TEST_PCALL(func)  do { \
		duk_ret_t _rc; \
		printf("*** %s (duk_pcall)\n", #func); \
		fflush(stdout); \
		duk_push_c_function(ctx, (func), 0); \
		_rc = duk_pcall(ctx, 0); \
		printf("==> rc=%d, result='%s'\n", (int) _rc, duk_safe_to_string(ctx, -1)); \
		fflush(stdout); \
		duk_pop(ctx); \
	} while (0)
