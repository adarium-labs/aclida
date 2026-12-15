#!/usr/bin/env bash
# test_build_all_crates.sh - self-test of tools/ci/build_all_crates.sh, without Ada.
#
# A fake `alr` on PATH records, for each call, the directory it ran in, the
# ACLIDA_BUILD_MODE it saw and its arguments. The script runs from a fixture
# tree (its ROOT is the fixture), so nothing of the real libs/ is touched.
#
# Cases: the exact call sequence (7 roots x development then release, the
# release pass with --release, then the two closure normalisations unchanged);
# a failure injected on layout in release stops the run with RC != 0 and a
# message naming the crate and the mode; a failure of a normalisation
# propagates its RC.
#
# Usage: tools/test_build_all_crates.sh        (also: gmake test-build-all-crates)
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/aclida-build-all-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

FIX="$WORK/root"
BIN="$WORK/bin"
LOG="$WORK/alr.log"
FAILS=0

check() { # check <name> <command...>
   local name="$1"
   shift
   if "$@"; then
      echo "ok   $name"
   else
      echo "FAIL $name"
      FAILS=$((FAILS + 1))
   fi
}

# Fixture: a copy of the script and its switches file, one empty directory per crate.
mkdir -p "$FIX/tools/ci" "$BIN"
cp "$HERE/ci/build_all_crates.sh" "$HERE/ci/ci_build_switches.sh" "$FIX/tools/ci/"
for crate in common style reflow layout aclida_terminal docgen cli; do
   mkdir -p "$FIX/libs/$crate"
done

# Fake alr: logs "<root>|mode=<ACLIDA_BUILD_MODE or unset>|<arguments>". It exits 7 when
# FAKE_ALR_FAIL is "<root>|<mode>" (the mode being ACLIDA_BUILD_MODE, or unset).
cat >"$BIN/alr" <<'EOF'
#!/usr/bin/env bash
root="$(basename "$(pwd -P)")"
mode="${ACLIDA_BUILD_MODE:-unset}"
echo "$root|mode=$mode|$*" >>"$FAKE_ALR_LOG"
if [ "${FAKE_ALR_FAIL:-}" = "$root|$mode" ]; then
   echo "fake alr: injected failure in $root ($mode)" >&2
   exit 7
fi
exit 0
EOF
chmod +x "$BIN/alr"

# run <injected failure or empty>: runs the script, sets RC and OUT.
# The caller's ACLIDA_BUILD_MODE and ACLIDA_CI_BUILD_SWITCHES are removed: the cases are fixed.
run() {
   : >"$LOG"
   OUT=$(env -u ACLIDA_BUILD_MODE -u ACLIDA_CI_BUILD_SWITCHES \
      PATH="$BIN:$PATH" FAKE_ALR_LOG="$LOG" FAKE_ALR_FAIL="$1" \
      bash "$FIX/tools/ci/build_all_crates.sh" 2>&1)
   RC=$?
}

SW="-s -m -m2"
EXPECTED="$WORK/expected.log"
{
   for crate in common style reflow layout aclida_terminal docgen cli; do
      echo "$crate|mode=debug|-n build -- $SW"
      echo "$crate|mode=release|-n build --release -- $SW"
   done
   echo "cli|mode=unset|-n build --profiles=*=release -- $SW"
   echo "docgen|mode=unset|-n build --profiles=*=release -- $SW"
} >"$EXPECTED"

run ""
check "clean run: exit 0" [ "$RC" -eq 0 ]
check "clean run: exact call sequence (dev then release per crate, normalisation unchanged)" \
   cmp -s "$EXPECTED" "$LOG"
check "clean run: every release build passes --release" \
   [ "$(grep -c '|mode=release|-n build --release -- ' "$LOG")" -eq 7 ]
check "clean run: no development build passes --release" \
   [ "$(grep -c '|mode=debug|.*--release' "$LOG")" -eq 0 ]
check "clean run: summary line" \
   grep -q "build_all_crates: all 7 crates built in development and release" <<<"$OUT"

run "layout|release"
check "layout release failure: exit 1" [ "$RC" -eq 1 ]
check "layout release failure: message names crate and mode" \
   grep -q "build_all_crates: layout (release) build failed" <<<"$OUT"
check "layout release failure: stops there (no later crate built)" \
   bash -c "! grep -q '^aclida_terminal|' '$LOG' && ! grep -q '^cli|' '$LOG'"
check "layout release failure: earlier crates were built" \
   grep -q '^layout|mode=debug|' "$LOG"

run "cli|unset"
check "normalisation failure: RC of alr propagates" [ "$RC" -eq 7 ]
check "normalisation failure: docgen not reached" \
   bash -c "! grep -q '^docgen|mode=unset' '$LOG'"

echo
if [ "$FAILS" -ne 0 ]; then
   echo "test_build_all_crates: $FAILS check(s) failed"
   exit 1
fi
echo "test_build_all_crates: all checks passed"
