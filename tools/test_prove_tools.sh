#!/usr/bin/env bash
# test_prove_tools.sh
#
# Self-test of the proof result-directory selection (tools/prove_lib.sh, tools/prove_proof_dir.sh):
# the proof results are read only from the directory of the backend proven in this run, whatever
# other backend trees sit next to it. Fixtures are throw-away obj/ trees under a temporary directory;
# no prover runs and the obj/ of this checkout is never read.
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

#  A fixture repository: libs/<crate>/obj/<dirs>/gnatprove for each "crate:subdir" pair, created in
#  the order given (so both find(1) orders are covered by two fixtures with reversed arguments).
make_repo() {
   local repo="$1" spec
   shift
   mkdir -p "$repo"
   for spec in "$@"; do
      mkdir -p "$repo/libs/${spec%%:*}/obj/${spec#*:}/gnatprove"
      : >"$repo/libs/${spec%%:*}/obj/${spec#*:}/gnatprove/gnatprove.out"
   done
}

A="$WORK/a" # stale tree created first
B="$WORK/b" # stale tree created last
make_repo "$A" common:wide_wide_string common:standard
make_repo "$B" common:standard common:wide_wide_string

for repo in "$A" "$B"; do
   tag="$(basename "$repo")"
   STRING_TYPE=standard expect "$tag: standard selects obj/standard" 0 \
      "$repo/libs/common/obj/standard/gnatprove" -- prove_require_proof_dir "$repo" common
   STRING_TYPE=wide_wide_string expect "$tag: wide_wide_string selects its own tree" 0 \
      "$repo/libs/common/obj/wide_wide_string/gnatprove" -- prove_require_proof_dir "$repo" common
   WANT_ERR="no proof directory for STRING_TYPE=uxstring" STRING_TYPE=uxstring expect "$tag: absent backend is an error, no fallback" 1 "" -- \
      prove_require_proof_dir "$repo" common
done

#  Encoding: only the crates whose project appends it get the suffix.
C="$WORK/c"
make_repo "$C" cli:wide_wide_string/utf_8 cli:wide_wide_string/latin_1 common:wide_wide_string
STRING_TYPE=wide_wide_string expect "cli: default encoding utf_8" 0 \
   "$C/libs/cli/obj/wide_wide_string/utf_8/gnatprove" -- prove_require_proof_dir "$C" cli
STRING_TYPE=wide_wide_string ANYSTRING_WIDE_ENV_ENCODING=latin_1 expect "cli: encoding follows the env" 0 \
   "$C/libs/cli/obj/wide_wide_string/latin_1/gnatprove" -- prove_require_proof_dir "$C" cli
STRING_TYPE=wide_wide_string ANYSTRING_WIDE_ENV_ENCODING=latin_1 expect "common: no encoding suffix" 0 \
   "$C/libs/common/obj/wide_wide_string/gnatprove" -- prove_require_proof_dir "$C" common
WANT_ERR="no proof directory for STRING_TYPE=wide_wide_string" STRING_TYPE=wide_wide_string ANYSTRING_WIDE_ENV_ENCODING=ascii expect "cli: other encoding absent is an error" 1 "" -- \
   prove_require_proof_dir "$C" cli
WANT_ERR="no proof directory for STRING_TYPE=standard" STRING_TYPE=standard expect "cli: standard has no tree even if wide ones exist" 1 "" -- \
   prove_require_proof_dir "$C" cli

#  Freshness: a tree whose report predates the run marker is refused, never replaced by another.
D="$WORK/d"
make_repo "$D" common:standard common:wide_wide_string
touch -d '2001-01-01' "$D/libs/common/obj/standard/gnatprove/gnatprove.out"
: >"$WORK/marker"
touch -d '2001-01-02' "$WORK/marker"
touch "$D/libs/common/obj/wide_wide_string/gnatprove/gnatprove.out"
WANT_ERR="was not written by this run" STRING_TYPE=standard expect "stale report of the proven backend is refused (fresh other tree ignored)" 1 "" -- \
   prove_require_proof_dir "$D" common "$WORK/marker"
STRING_TYPE=wide_wide_string expect "fresh report of the proven backend is accepted" 0 \
   "$D/libs/common/obj/wide_wide_string/gnatprove" -- prove_require_proof_dir "$D" common "$WORK/marker"
touch "$D/libs/common/obj/standard/gnatprove/gnatprove.out"
touch -d '2001-01-01' "$D/libs/common/obj/wide_wide_string/gnatprove/gnatprove.out"
STRING_TYPE=standard expect "stale clean/red other tree does not matter once standard is fresh" 0 \
   "$D/libs/common/obj/standard/gnatprove" -- prove_require_proof_dir "$D" common "$WORK/marker"

#  The CLI wrapper used by the Makefile.
WANT_ERR="usage: prove_proof_dir.sh" STRING_TYPE=standard expect "prove_proof_dir.sh rejects an unknown crate" 2 "" -- \
   bash "$REPO_ROOT/tools/prove_proof_dir.sh" no_such_crate
WANT_ERR="unknown STRING_TYPE 'bogus'" STRING_TYPE=bogus expect "bad STRING_TYPE is refused" 2 "" -- \
   bash "$REPO_ROOT/tools/prove_proof_dir.sh" common

#  End to end: a FULL-crate tools/prove.sh run (no -u) against a stub `alr` that plays the prover.
#  The run must be red unless the proven backend's report exists and is newer than the run start,
#  whatever another backend's tree holds.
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
run_full() { # STRING_TYPE STUB_WRITE
   PATH="$FX/bin:$PATH" PROOF_CACHE_DIR="$WORK/fx-cache" STRING_TYPE="$1" STUB_WRITE="$2" \
      bash "$FX/tools/prove.sh" common
}
OBJ="$FX/libs/common/obj"
mkdir -p "$OBJ/wide_wide_string/gnatprove"
echo stale >"$OBJ/wide_wide_string/gnatprove/gnatprove.out"
touch -d 2001-01-01 "$OBJ/wide_wide_string/gnatprove/gnatprove.out"
mkdir -p "$OBJ/standard/gnatprove"
echo stale >"$OBJ/standard/gnatprove/gnatprove.out"
touch -d 2001-01-01 "$OBJ/standard/gnatprove/gnatprove.out"

full_out() { run_full "$@" | grep -E '^(ok|FAIL) ' | sed 's/ (.*//'; return "${PIPESTATUS[0]}"; }
WANT_ERR="" expect "full crate: fresh report of the proven backend is ok" 0 "ok    common" -- \
   full_out standard "$OBJ/standard"
WANT_ERR="no fresh proof directory of this backend" expect "full crate: nothing written, stale old report => FAIL" 1 \
   "FAIL  common" -- full_out standard ""
WANT_ERR="no fresh proof directory of this backend" expect "full crate: only another backend's fresh tree => FAIL" 1 \
   "FAIL  common" -- full_out standard "$OBJ/wide_wide_string"

if [ "$failures" -eq 0 ]; then
   echo "test-prove-tools: $case_no case(s) passed"
   exit 0
fi
echo "test-prove-tools: $failures of $case_no case(s) FAILED" >&2
exit 1
