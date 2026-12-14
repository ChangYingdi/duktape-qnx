#!/bin/sh
# Regenerate expected/<name>.expected from cases/<name>.c.
#
# Upstream runtests compares a test's full stdout against the
# concatenation of ALL /*=== ... ===*/ blocks in the case file, in
# order. (The phase-2 first cut of expected/ captured only the first
# block, which truncated test-buffer-to-string and test-get-string.)
#
# One documented adjustment: test-error's expected block contains
# `lineNumber: N` values that upstream recorded against the case
# file's own line numbering. Our build prepends api_test_preamble.h
# (35 lines) to the case file (see build-apitests.sh), so every
# reported line number shifts by exactly the preamble length. The
# regenerated test-error.expected has the shift applied; all other
# content is verbatim from the case file.
set -u
cd "$(dirname "$0")"
PREAMBLE_LINES=$(wc -l < api_test_preamble.h)
for src in cases/*.c; do
    name=$(basename "$src" .c)
    awk '/^\/\*===$/{f=1;next} /^===\*\/$/{f=0;next} f' "$src" > "expected/$name.expected"
done
python3 - "$PREAMBLE_LINES" <<'EOF'
import re, sys
shift = int(sys.argv[1])
p = 'expected/test-error.expected'
s = open(p).read()
s = re.sub(r'(?m)^lineNumber: (\d+)$', lambda m: f'lineNumber: {int(m.group(1)) + shift}', s)
open(p, 'w').write(s)
print(f'test-error.expected: lineNumber values shifted by +{shift} (preamble length)')
EOF
echo "expected/ regenerated from cases/"
