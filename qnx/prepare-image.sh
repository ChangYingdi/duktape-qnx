#!/bin/sh
# Rewrite the payload source paths in the mkqnximage snippets to this
# checkout's location. The snippets ship with the original author's
# absolute paths; mkqnximage needs host paths, so a fresh clone must
# run this once (idempotent) before `mkqnximage --clean`.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ROOT="$ROOT" python3 - <<'PY'
import os, re
root = os.environ["ROOT"]
for name in ("ifs_files.custom", "data_files.custom"):
    path = os.path.join(root, "image/local/snippets", name)
    text = open(path).read()
    # =<any host prefix>/(build|qnx)/...  ->  =<this checkout>/(build|qnx)/...
    new = re.sub(r"=[^\s]*?/(build|qnx)/", lambda m: "=" + root + "/" + m.group(1) + "/", text)
    if new != text:
        open(path, "w").write(new)
        print("rewrote", path)
    else:
        print("already pointing at this checkout:", path)
PY
