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

# expect NAME EXPECTED_STATUS EXPECTED_STDOUT -- COMMAND...  (stdout compared exactly)
expect() {
   local name="$1" want_rc="$2" want_out="$3" out rc
   shift 4
   case_no=$((case_no + 1))
   out="$("$@" 2>"$WORK/err")"
   rc=$?
   if [ "$rc" -eq "$want_rc" ] && [ "$out" = "$want_out" ]; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name: rc=$rc (want $want_rc) out='$out' (want '$want_out') err='$(cat "$WORK/err")'"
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
   STRING_TYPE=uxstring expect "$tag: absent backend is an error, no fallback" 1 "" -- \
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
STRING_TYPE=wide_wide_string ANYSTRING_WIDE_ENV_ENCODING=ascii expect "cli: other encoding absent is an error" 1 "" -- \
   prove_require_proof_dir "$C" cli
STRING_TYPE=standard expect "cli: standard has no tree even if wide ones exist" 1 "" -- \
   prove_require_proof_dir "$C" cli

#  Freshness: a tree whose report predates the run marker is refused, never replaced by another.
D="$WORK/d"
make_repo "$D" common:standard common:wide_wide_string
touch -d '2001-01-01' "$D/libs/common/obj/standard/gnatprove/gnatprove.out"
: >"$WORK/marker"
touch -d '2001-01-02' "$WORK/marker"
touch "$D/libs/common/obj/wide_wide_string/gnatprove/gnatprove.out"
STRING_TYPE=standard expect "stale report of the proven backend is refused (fresh other tree ignored)" 1 "" -- \
   prove_require_proof_dir "$D" common "$WORK/marker"
STRING_TYPE=wide_wide_string expect "fresh report of the proven backend is accepted" 0 \
   "$D/libs/common/obj/wide_wide_string/gnatprove" -- prove_require_proof_dir "$D" common "$WORK/marker"
touch "$D/libs/common/obj/standard/gnatprove/gnatprove.out"
touch -d '2001-01-01' "$D/libs/common/obj/wide_wide_string/gnatprove/gnatprove.out"
STRING_TYPE=standard expect "stale clean/red other tree does not matter once standard is fresh" 0 \
   "$D/libs/common/obj/standard/gnatprove" -- prove_require_proof_dir "$D" common "$WORK/marker"

#  The CLI wrapper used by the Makefile.
STRING_TYPE=standard expect "prove_proof_dir.sh rejects an unknown crate" 2 "" -- \
   bash "$REPO_ROOT/tools/prove_proof_dir.sh" no_such_crate
STRING_TYPE=bogus expect "bad STRING_TYPE is refused" 2 "" -- \
   bash "$REPO_ROOT/tools/prove_proof_dir.sh" common

if [ "$failures" -eq 0 ]; then
   echo "test-prove-tools: $case_no case(s) passed"
   exit 0
fi
echo "test-prove-tools: $failures of $case_no case(s) FAILED" >&2
exit 1
