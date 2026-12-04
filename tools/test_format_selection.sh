#!/usr/bin/env bash
# test_format_selection.sh - self-test of the format selection that tools/pre_review.sh (FORMAT)
# and tools/format_code.sh (gmake format) share (tools/format_selection.sh).
#
# A throw-away repository holds a base commit on main, a feature branch that changes one Ada spec,
# and a source outside the change. gnatformat is a stub: --check reports the files containing BAD,
# a format run rewrites BAD to GOOD. No real formatter, no Alire, no network.
#
# Usage: tools/test_format_selection.sh     (also: gmake test-format-selection)
# Exit:  0 when every check passes; 1 otherwise.
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
T=$(mktemp -d "${TMPDIR:-/tmp}/format-selection-test.XXXXXX")
cleanup() { rm -rf "$T"; }
trap cleanup EXIT

REPO=$T/repo
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export GIT_CONFIG_NOSYSTEM=1
export STUB_LOG=$T/stub.log
export GNATFORMAT=$T/bin/gnatformat-stub
export ACLIDA_FORMAT_TOOLCHAIN=$REPO
FAILS=0
CASES=0

check() { # name command...
   local name=$1
   shift
   CASES=$((CASES + 1))
   if "$@"; then
      echo "ok - $name"
   else
      echo "not ok - $name"
      FAILS=$((FAILS + 1))
   fi
}

# ---------------------------------------------------------------------------
# Stubs: gnatformat (options skipped, --check, in-place rewrite) and alr (alr exec -- CMD ...)
# ---------------------------------------------------------------------------
mkdir -p "$T/bin"
cat >"$T/bin/gnatformat-stub" <<'STUB'
#!/usr/bin/env bash
check=0
files=()
while (( $# > 0 )); do
   case "$1" in
      --check) check=1 ;;
      -w|--charset) shift ;;
      -*) ;;
      *) files+=("$1") ;;
   esac
   shift
done
printf '%s\n' "${files[*]}" >>"$STUB_LOG"
rc=0
for f in "${files[@]}"; do
   [[ -f "$f" ]] || continue
   if grep -q BAD "$f"; then
      if (( check )); then
         echo "$f is not correctly formatted"
         rc=1
      else
         sed -i 's/BAD/GOOD/' "$f"
      fi
   fi
done
exit "$rc"
STUB
cat >"$T/bin/alr" <<'ALR'
#!/usr/bin/env bash
[[ "$1" == exec ]] || exit 2
shift
[[ "$1" == -- ]] && shift
exec "$@"
ALR
chmod +x "$T/bin/gnatformat-stub" "$T/bin/alr"
export PATH="$T/bin:$PATH"

# ---------------------------------------------------------------------------
# Fixture: base on main, feature branch changing one spec; tools copied from this checkout
# ---------------------------------------------------------------------------
mkdir -p "$REPO/libs/demo/src" "$REPO/libs/demo/tests/src" "$REPO/tools/ci"
git -C "$REPO" init -q -b main
cp "$HERE/format_code.sh" "$HERE/format_selection.sh" "$HERE/pre_review.sh" "$REPO/tools/"
cp "$HERE/ci/check_dco.sh" "$REPO/tools/ci/"
printf 'package Ok is\nend Ok;\n' >"$REPO/libs/demo/src/ok.ads"
printf -- '-- BAD outside the change\nprocedure Untouched is\nbegin\n   null;\nend Untouched;\n' \
   >"$REPO/libs/demo/src/untouched.adb"
printf -- '-- BAD in a test source, outside the change\n' >"$REPO/libs/demo/tests/src/t.adb"
git -C "$REPO" add -A
git -C "$REPO" commit -q -s -m "chore: base"
git -C "$REPO" checkout -q -b feat
printf 'package Changed is -- BAD\nend Changed;\n' >"$REPO/libs/demo/src/changed.ads"
git -C "$REPO" add -A
git -C "$REPO" commit -q -s -m "feat(demo): add changed"

# run_in REPO-relative command...: run in the fixture; sets OUT and RC
run_in() {
   set +e
   OUT="$(cd "$REPO" && "$@" 2>&1)"
   RC=$?
   set -e
}

# ---------------------------------------------------------------------------
# pre-review FORMAT reports the badly formatted changed file
# ---------------------------------------------------------------------------
run_in bash tools/pre_review.sh --base main
check "pre-review FORMAT: changed BAD file reported" grep -qxF "PRE-REVIEW FORMAT FAIL — not gnatformat-clean: libs/demo/src/changed.ads is not correctly formatted (run gmake format)" <<<"$OUT"

# ---------------------------------------------------------------------------
# gmake format (default selection): fixes the changed file, not the file outside the change
# ---------------------------------------------------------------------------
: >"$STUB_LOG"
run_in bash tools/format_code.sh --base main
check "format: exit 0" [ "$RC" -eq 0 ]
check "format: changed file fixed" grep -q GOOD "$REPO/libs/demo/src/changed.ads"
check "format: file outside the change not touched" grep -q BAD "$REPO/libs/demo/src/untouched.adb"
check "format: test source outside the change not touched" grep -q BAD "$REPO/libs/demo/tests/src/t.adb"
check "format: stub received the changed file only" \
   [ "$(cat "$STUB_LOG")" = "libs/demo/src/changed.ads" ]

# The fix is committed: pre-review FORMAT now passes
git -C "$REPO" commit -q -s -am "style(demo): format changed"
run_in bash tools/pre_review.sh --base main
check "pre-review FORMAT: passes after the format run" grep -q "^PRE-REVIEW FORMAT PASS" <<<"$OUT"

# ---------------------------------------------------------------------------
# Working-tree selection: an untracked source and a tracked change are formatted too
# ---------------------------------------------------------------------------
printf 'package Wip is -- BAD\nend Wip;\n' >"$REPO/libs/demo/src/wip.ads"
printf 'package Ok is -- BAD\nend Ok;\n' >"$REPO/libs/demo/src/ok.ads"
: >"$STUB_LOG"
run_in bash tools/format_code.sh --base main
check "worktree: untracked and tracked changes formatted" \
   bash -c "grep -q GOOD '$REPO/libs/demo/src/wip.ads' && grep -q GOOD '$REPO/libs/demo/src/ok.ads'"
check "worktree: outside file still untouched" grep -q BAD "$REPO/libs/demo/src/untouched.adb"
check "worktree: stub got the committed change and the two working-tree sources" \
   [ "$(cat "$STUB_LOG")" = "libs/demo/src/changed.ads libs/demo/src/ok.ads libs/demo/src/wip.ads" ]

# ---------------------------------------------------------------------------
# Nothing changed: no formatter call (main against itself)
# ---------------------------------------------------------------------------
git -C "$REPO" checkout -q -- libs
rm -f "$REPO/libs/demo/src/wip.ads"
git -C "$REPO" checkout -q main
: >"$STUB_LOG"
run_in bash tools/format_code.sh
check "nothing changed: exit 0" [ "$RC" -eq 0 ]
check "nothing changed: message" grep -q "nothing to format" <<<"$OUT"
check "nothing changed: no formatter call" [ ! -s "$STUB_LOG" ]

# ---------------------------------------------------------------------------
# --all: the whole tree, the outside file included
# ---------------------------------------------------------------------------
: >"$STUB_LOG"
run_in bash tools/format_code.sh --all
check "all: exit 0" [ "$RC" -eq 0 ]
check "all: outside file formatted" grep -q GOOD "$REPO/libs/demo/src/untouched.adb"
check "all: test source formatted" grep -q GOOD "$REPO/libs/demo/tests/src/t.adb"
check "all: FORMAT_ALL=1 is the same" bash -c "git -C '$REPO' checkout -q -- libs && cd '$REPO' && FORMAT_ALL=1 bash tools/format_code.sh && grep -q GOOD libs/demo/src/untouched.adb"

# ---------------------------------------------------------------------------
# Usage errors
# ---------------------------------------------------------------------------
run_in bash tools/format_code.sh --base no-such-ref
check "bad base: exit 2" [ "$RC" -eq 2 ]
check "bad base: message" grep -q "is not a commit" <<<"$OUT"
run_in bash tools/format_code.sh --bogus
check "unknown argument: exit 2" [ "$RC" -eq 2 ]

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "format selection self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "format selection self-test: all $CASES checks passed (gnatformat is a stub)"
