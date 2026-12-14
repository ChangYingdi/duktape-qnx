# Duktape patches for this recipe live in the port repository, not in
# this directory: `qnx/patches/0001..0012` (Python-3 fixes for the
# upstream host tools — see PORTING.md §3 for the catalogue). The
# recipe's common.mk delegates the build to the repository's own
# `qnx/build.sh`, which applies those patches to a scratch copy of
# the upstream release; `vendor/` is never modified.
#
# No patches against the upstream C engine sources exist in this
# port, and none are needed for QNX 8.0.
