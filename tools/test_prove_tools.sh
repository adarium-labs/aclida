#!/usr/bin/env bash
# test_prove_tools.sh
#
# Self-test of the proof result-directory selection (tools/prove_lib.sh, tools/prove_proof_dir.sh):
# the proof results are read only from libs/<crate>/obj/gnatprove, the directory the crate's
# Object_Dir produces, and only when the report is fresh. Fixtures are throw-away obj/ trees under
# a temporary directory; no prover runs and the obj/ of this checkout is never read.
#
# Usage: tools/test_prove_tools.sh
# Exit:  0 when every case passes; 1 otherwise.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# shellcheck source=tools/prove_lib.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/prove_lib.sh"

failures=0
case_no=0

# expect NAME EXPECTED_STATUS EXPECTED_STDOUT -- COMMAND...  (stdout compared exactly; when WANT_ERR
# is set, stderr must contain that substring, otherwise stderr must be empty; WANT_ERR is reset)
expect() {
   local name="$1" want_rc="$2" want_out="$3" out rc err_ok=1 want_err="${WANT_ERR:-}"
   WANT_ERR=""
   shift 4
   case_no=$((case_no + 1))
   out="$("$@" 2>"$WORK/err")"
   rc=$?
   if [ -n "$want_err" ]; then
      grep -qF -- "$want_err" "$WORK/err" || err_ok=0
   else
      [ ! -s "$WORK/err" ] || err_ok=0
   fi
   if [ "$rc" -eq "$want_rc" ] && [ "$out" = "$want_out" ] && [ "$err_ok" -eq 1 ]; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name: rc=$rc (want $want_rc) out='$out' (want '$want_out') err='$(cat "$WORK/err")' (want '${want_err:-<empty>}')"
      failures=$((failures + 1))
   fi
}

#  A fixture repository: libs/<crate>/obj/<dirs>/gnatprove for each "crate:subdir" pair (subdir
#  empty for the crate's own obj/gnatprove).
make_repo() {
   local repo="$1" spec
   shift
   mkdir -p "$repo"
   for spec in "$@"; do
      mkdir -p "$repo/libs/${spec%%:*}/obj/${spec#*:}/gnatprove"
      : >"$repo/libs/${spec%%:*}/obj/${spec#*:}/gnatprove/gnatprove.out"
   done
}

#  Selection: the crate's own obj/gnatprove, and nothing else.
A="$WORK/a"
make_repo "$A" common: cli:
expect "common selects obj/gnatprove" 0 "$A/libs/common/obj/gnatprove" -- prove_require_proof_dir "$A" common
expect "cli selects obj/gnatprove" 0 "$A/libs/cli/obj/gnatprove" -- prove_require_proof_dir "$A" cli

#  A tree left under an older per-backend layout is never consulted.
B="$WORK/b"
make_repo "$B" common:standard
WANT_ERR="no proof directory" expect "legacy obj/<backend>/gnatprove is not used" 1 "" -- \
   prove_require_proof_dir "$B" common

#  Freshness: a tree whose report predates the run marker is refused.
D="$WORK/d"
make_repo "$D" common:
: >"$WORK/marker"
touch -d '2001-01-02' "$WORK/marker"
touch -d '2001-01-01' "$D/libs/common/obj/gnatprove/gnatprove.out"
WANT_ERR="was not written by this run" expect "stale report is refused" 1 "" -- \
   prove_require_proof_dir "$D" common "$WORK/marker"
touch "$D/libs/common/obj/gnatprove/gnatprove.out"
expect "fresh report is accepted" 0 "$D/libs/common/obj/gnatprove" -- \
   prove_require_proof_dir "$D" common "$WORK/marker"

#  The CLI wrapper used by the Makefile.
WANT_ERR="usage: prove_proof_dir.sh" expect "prove_proof_dir.sh rejects an unknown crate" 2 "" -- \
   bash "$REPO_ROOT/tools/prove_proof_dir.sh" no_such_crate

#  End to end: a FULL-crate tools/prove.sh run (no -u) against a stub `alr` that plays the prover.
#  The run must be red unless the report exists and is newer than the run start.
FX="$WORK/fx"
mkdir -p "$FX/tools" "$FX/libs/common/config" "$FX/libs/cli" "$FX/bin"
cp "$REPO_ROOT"/tools/prove.sh "$REPO_ROOT"/tools/prove_lib.sh "$REPO_ROOT"/tools/prove_findings.sh \
   "$REPO_ROOT"/tools/stack_limit.sh "$FX/tools/"
: >"$FX/libs/common/config/aclida_common_config.gpr"
cat >"$FX/bin/alr" <<'STUB'
#!/usr/bin/env bash
# alr stub: `exec -- <prover> --version` prints nothing; `exec -- <prover> -P ...` plays an analysis
# that writes $STUB_WRITE/gnatprove.out (relative to the crate) unless STUB_WRITE is empty.
case "$*" in
   *--version*) exit 0 ;;
   exec*" -P "*)
      echo "Phase 3 of 3: flow analysis and proof ..."
      if [ -n "${STUB_WRITE:-}" ]; then
         mkdir -p "$STUB_WRITE/gnatprove"
         echo "summary" >"$STUB_WRITE/gnatprove/gnatprove.out"
      fi
      exit 0
      ;;
esac
exit 0
STUB
chmod +x "$FX/bin/alr"
run_full() { # STUB_WRITE
   PATH="$FX/bin:$PATH" PROOF_CACHE_DIR="$WORK/fx-cache" STUB_WRITE="$1" \
      bash "$FX/tools/prove.sh" common
}
OBJ="$FX/libs/common/obj"
mkdir -p "$OBJ/gnatprove"
echo stale >"$OBJ/gnatprove/gnatprove.out"
touch -d 2001-01-01 "$OBJ/gnatprove/gnatprove.out"

full_out() { run_full "$@" | grep -E '^(ok|FAIL) ' | sed 's/ (.*//'; return "${PIPESTATUS[0]}"; }
WANT_ERR="" expect "full crate: fresh report is ok" 0 "ok    common" -- \
   full_out "$OBJ"
WANT_ERR="no fresh proof directory" expect "full crate: nothing written, stale old report => FAIL" 1 \
   "FAIL  common" -- full_out ""

if [ "$failures" -eq 0 ]; then
   echo "test-prove-tools: $case_no case(s) passed"
   exit 0
fi
echo "test-prove-tools: $failures of $case_no case(s) FAILED" >&2
exit 1
