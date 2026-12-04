#!/usr/bin/env bash
# test_prove_tools.sh
#
# Self-test of the proof tools:
#   - the proof result-directory selection (tools/prove_lib.sh, tools/prove_proof_dir.sh): the proof
#     results are read only from libs/<crate>/obj/gnatprove, the directory the crate's Object_Dir
#     produces, and only when the report is fresh. Fixtures are throw-away obj/ trees under a
#     temporary directory; no prover runs and the obj/ of this checkout is never read.
#   - the ratchet (tools/prove_diff.sh): exit status on an aborted or missing capture, and the
#     normalisation of the prover status before the comparison with a baseline.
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

# ---------------------------------------------------------------------------
#  tools/prove_diff.sh: the ratchet. Each fixture is a copy of the three scripts
#  under a throw-away root, a stub `alr` (so the cache namespace is "unknown"),
#  captures under PROOF_CACHE_DIR and baselines under tools/proof_baseline/.
#  Every case asserts the exit status AND the message, and that comm(1) never
#  complains about the order of a baseline.
# ---------------------------------------------------------------------------

#  A fixture root: the scripts, an empty proof_baseline/, a crate directory for
#  the namespace probe, and a stub alr that fails (token "unknown").
diff_repo() { # ROOT
   mkdir -p "$1/tools/proof_baseline" "$1/libs/cli" "$1/bin"
   cp "$REPO_ROOT/tools/prove_diff.sh" "$REPO_ROOT/tools/prove_lib.sh" \
      "$REPO_ROOT/tools/prove_findings.sh" "$1/tools/"
   printf '#!/usr/bin/env bash\nexit 1\n' >"$1/bin/alr"
   chmod +x "$1/bin/alr"
}

run_diff() { # ROOT [ARGS...]
   local root="$1"
   shift
   PATH="$root/bin:$PATH" PROOF_CACHE_DIR="$root/cache" bash "$root/tools/prove_diff.sh" "$@" 2>&1
}

#  diff_expect NAME WANT_RC WANT_TEXT ROOT [ARGS...]: the exit status is WANT_RC, the output (stdout
#  and stderr) contains WANT_TEXT (when not empty) and never reports an unsorted baseline.
diff_expect() {
   local name="$1" want_rc="$2" want_text="$3" root="$4" out rc
   shift 4
   case_no=$((case_no + 1))
   out="$(run_diff "$root" "$@")"
   rc=$?
   if [ "$rc" -eq "$want_rc" ] && { [ -z "$want_text" ] || grep -qF -- "$want_text" <<<"$out"; } &&
      ! grep -q 'not in sorted order' <<<"$out"; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name: rc=$rc (want $want_rc), want text '$want_text'"
      printf '     | %s\n' "$out"
      failures=$((failures + 1))
   fi
}

#  ensure NAME COMMAND...: a plain assertion, counted as a case.
ensure() {
   local name="$1"
   shift
   case_no=$((case_no + 1))
   if "$@"; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name"
      failures=$((failures + 1))
   fi
}

#  A capture of prove.sh's shape (`#key=value` header, then gnatprove's oneline diagnostics), read from stdin.
write_capture() { # ROOT CRATE < BODY
   local dir="$1/cache/unknown/$2"
   mkdir -p "$dir"
   { printf '#prove-capture=1\n#scope=full\n#mode=full\n#args=-k\n'; cat; } >"$dir/last-run.txt"
}

#  A baseline as committed: its `#` header, then the `crate|file|kind|severity|detail` lines (stdin).
write_baseline() { # ROOT CRATE < LINES
   { printf '#mode=full\n#args=-k\n'; cat; } >"$1/tools/proof_baseline/$2.txt"
}

#  -- (b) an aborted or missing capture is a failure, never "0 NEW" ----------

B1="$WORK/diff-b1"
diff_repo "$B1"
write_baseline "$B1" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail
EOF
write_baseline "$B1" style <<'EOF'
style|aclida-y.adb|check|medium|assertion might fail
EOF
write_capture "$B1" style <<'EOF'
libs/style/src/aclida-y.adb:12:3: medium: assertion might fail
Summary logged in /tmp/gnatprove.out
EOF
#  common was never proved (no capture) and has a baseline: its absence must not pass.
diff_expect "default selection: baselined crate with no capture fails, naming it" 1 "common: no capture" "$B1"
diff_expect "explicit crate with no capture fails, naming it" 1 "common: no capture" "$B1" common

B2="$WORK/diff-b2"
diff_repo "$B2"
write_baseline "$B2" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail
EOF
write_capture "$B2" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "analysed capture matching its baseline: ok (guard)" 0 "no new finding in common" "$B2" common

#  An aborted run (compile error, no analysis summary) is an error, also when rewriting a baseline.
B3="$WORK/diff-b3"
diff_repo "$B3"
write_baseline "$B3" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail
EOF
write_capture "$B3" common <<'EOF'
libs/common/src/aclida-x.adb:3:9: error: "Foo" is undefined
gnatprove: unrecoverable error
EOF
cp "$B3/tools/proof_baseline/common.txt" "$WORK/diff-b3.before"
diff_expect "aborted capture (no summary) fails, naming the crate" 1 "common: capture has no analysis report" "$B3" common
diff_expect "--update-baseline on an aborted capture fails" 1 "common: capture has no analysis report" "$B3" \
   --update-baseline common
ensure "--update-baseline on an aborted capture leaves the baseline untouched" \
   cmp -s "$WORK/diff-b3.before" "$B3/tools/proof_baseline/common.txt"

#  gnatprove's "I analysed nothing" is not a result to record either.
B4="$WORK/diff-b4"
diff_repo "$B4"
write_capture "$B4" common <<'EOF'
gnatprove: no checks generated
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "--update-baseline on a run that analysed nothing fails" 1 "analysed nothing" "$B4" \
   --update-baseline common
ensure "no-checks capture did not create a baseline" test ! -e "$B4/tools/proof_baseline/common.txt"
write_baseline "$B4" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail
EOF
diff_expect "a run that analysed nothing is not compared against a baseline either" 1 "analysed nothing" "$B4" common

B5="$WORK/diff-b5"
diff_repo "$B5"
write_capture "$B5" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "--update-baseline on a clean capture records it and exits 0 (guard)" 0 "baseline rewritten" "$B5" \
   --update-baseline common

#  -- (c) the prover status of an unproved check is not part of its identity ----

#  Same check, different prover status between the baseline run and this one.
C1="$WORK/diff-c1"
diff_repo "$C1"
write_baseline "$C1" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail [provers reached step limit before completing the proof]
EOF
write_capture "$C1" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail [provers gave up before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "status 'gave up' vs 'reached step limit' is the same check: no NEW" 0 "no new finding in common" \
   "$C1" common

#  The counter-example hint comes and goes with the status.
C2="$WORK/diff-c2"
diff_repo "$C2"
write_baseline "$C2" common <<'EOF'
common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [provers reached step limit before completing the proof]
EOF
write_capture "$C2" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail, cannot prove upper bound for Index + 1 (e.g. when Index = Token_Index'Last) [reason for check: result of addition must fit in a 32-bits machine integer] [provers gave up before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "counter-example hint '(e.g. when ...)' is not part of the identity: no NEW" 0 \
   "no new finding in common" "$C2" common

#  The parenthesised status forms.
C3="$WORK/diff-c3"
diff_repo "$C3"
write_baseline "$C3" common <<'EOF'
common|aclida-x.adb|check|medium|postcondition might fail (step limit reached)
common|aclida-x.adb|check|medium|precondition might fail (provers gave up)
EOF
write_capture "$C3" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: postcondition might fail (step and memory limit reached)
libs/common/src/aclida-x.adb:40:3: medium: precondition might fail (provers gave up)
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "parenthesised status variants are the same checks: no NEW" 0 "no new finding in common" "$C3" common

#  The bracketed status with "step and memory", and the same bracket on a check with a counter-example.
C7="$WORK/diff-c7"
diff_repo "$C7"
write_baseline "$C7" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail [provers reached step and memory limit before completing the proof]
EOF
write_capture "$C7" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail [provers reached step limit before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "bracketed 'step and memory limit' status is the same check: no NEW" 0 "no new finding in common" \
   "$C7" common

#  Not merged: a different operand is a different check, whatever the status.
C4="$WORK/diff-c4"
diff_repo "$C4"
write_baseline "$C4" common <<'EOF'
common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1 [reason for check: result of addition must fit in a 32-bits machine integer] [provers reached step limit before completing the proof]
EOF
write_capture "$C4" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail, cannot prove upper bound for Index + 2 [reason for check: result of addition must fit in a 32-bits machine integer] [provers gave up before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "a different operand stays NEW whatever its status" 1 "cannot prove upper bound for Index + 2 [reason" \
   "$C4" common

#  Not merged: a counter-example value with parentheses is kept (a NEW at worst, never a merge).
C5="$WORK/diff-c5"
diff_repo "$C5"
write_baseline "$C5" common <<'EOF'
common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1
EOF
write_capture "$C5" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail, cannot prove upper bound for Index + 1 (e.g. when Natural (Index) = 3) [provers gave up before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "a counter-example with parentheses is kept, so it is not merged" 1 "1 NEW finding" "$C5" common

#  Multiplicity survives the normalisation: one baseline finding, two captured occurrences.
C6="$WORK/diff-c6"
diff_repo "$C6"
write_baseline "$C6" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail [provers reached step limit before completing the proof]
EOF
write_capture "$C6" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail [provers gave up before completing the proof]
libs/common/src/aclida-x.adb:40:3: medium: assertion might fail (step limit reached)
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "two occurrences against one baseline entry: exactly 1 NEW" 1 "1 NEW finding" "$C6" common

if [ "$failures" -eq 0 ]; then
   echo "test-prove-tools: $case_no case(s) passed"
   exit 0
fi
echo "test-prove-tools: $failures of $case_no case(s) FAILED" >&2
exit 1
