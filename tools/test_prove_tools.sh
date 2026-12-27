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
      echo "FAIL $case_no $name: rc=$rc (want $want_rc) out='$out' (want '$want_out') " \
         "err='$(cat "$WORK/err")' (want '${want_err:-<empty>}')"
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
#  PROOF_CACHE=off: this case is about the freshness of the report, not the VC cache (its
#  toolchain is not faked here, see the generation cases at the end).
run_full() { # STUB_WRITE
   PATH="$FX/bin:$PATH" PROOF_CACHE=off PROOF_CACHE_DIR="$WORK/fx-cache" STUB_WRITE="$1" \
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
diff_expect "aborted capture (no summary) fails, naming the crate" 1 \
   "common: capture has no analysis report" "$B3" common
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

#  -- (b2) the baseline a rewrite records is the normalised form of the capture --

#  The bodies (`#` header dropped) of a baseline are exactly the normalised findings of its capture,
#  sorted: no source position, no prover status, no counter-example hint.
baseline_body_is() { # BASELINE EXPECTED
   diff <(grep -v '^#' "$1") "$2" >/dev/null
}
W1="$WORK/diff-w1"
diff_repo "$W1"
write_capture "$W1" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail (e.g. when X = 1) [provers gave up]
libs/common/src/aclida-x.adb:40:3: medium: postcondition might fail (step limit reached)
libs/common/src/aclida-x.adb:41:3: high: precondition might fail [provers reached step limit]
Summary logged in /tmp/gnatprove.out
EOF
printf '%s\n' \
   'common|aclida-x.adb|check|medium|assertion might fail' \
   'common|aclida-x.adb|check|medium|postcondition might fail' \
   'common|aclida-x.adb|check|high|precondition might fail' | sort >"$W1/expected.txt"
diff_expect "--update-baseline on a decorated capture records it" 0 "baseline rewritten" "$W1" \
   --update-baseline common
ensure "the baseline written from a decorated capture is its normalised findings, sorted" \
   baseline_body_is "$W1/tools/proof_baseline/common.txt" "$W1/expected.txt"
ensure "the baseline written from a decorated capture carries no status or hint" \
   bash -c '! grep -v "^#" "$1" | grep -qE "provers|e\.g\. when|limit reached|:[0-9]"' _ \
   "$W1/tools/proof_baseline/common.txt"
diff_expect "prove-diff against the baseline it just wrote: no NEW" 0 "no new finding in common" "$W1" common

#  A decorated baseline as committed before normalisation, against the same findings captured now:
#  still no NEW (both sides go through the same normaliser).
W2="$WORK/diff-w2"
diff_repo "$W2"
write_baseline "$W2" common <<'EOF'
common|aclida-x.adb|check|medium|assertion might fail (e.g. when X = 1) [provers reached step limit]
EOF
write_capture "$W2" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail [provers gave up]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "a decorated baseline against its plain capture: no NEW" 0 "no new finding in common" "$W2" common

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
write_baseline "$C2" common < <(printf '%s %s %s\n' \
   'common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1' \
   '[reason for check: result of addition must fit in a 32-bits machine integer]' \
   '[provers reached step limit before completing the proof]')
write_capture "$C2" common < <(printf '%s %s %s %s\n' \
   "libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail," \
   "cannot prove upper bound for Index + 1 (e.g. when Index = Token_Index'Last)" \
   "[reason for check: result of addition must fit in a 32-bits machine integer]" \
   "[provers gave up before completing the proof]"
echo "Summary logged in /tmp/gnatprove.out")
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
write_baseline "$C7" common < <(printf '%s %s\n' \
   'common|aclida-x.adb|check|medium|assertion might fail' \
   '[provers reached step and memory limit before completing the proof]')
write_capture "$C7" common <<'EOF'
libs/common/src/aclida-x.adb:12:3: medium: assertion might fail [provers reached step limit before completing the proof]
Summary logged in /tmp/gnatprove.out
EOF
diff_expect "bracketed 'step and memory limit' status is the same check: no NEW" 0 "no new finding in common" \
   "$C7" common

#  Not merged: a different operand is a different check, whatever the status.
C4="$WORK/diff-c4"
diff_repo "$C4"
write_baseline "$C4" common < <(printf '%s %s %s\n' \
   'common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1' \
   '[reason for check: result of addition must fit in a 32-bits machine integer]' \
   '[provers reached step limit before completing the proof]')
write_capture "$C4" common < <(printf '%s %s %s %s\n' \
   'libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail,' \
   'cannot prove upper bound for Index + 2' \
   '[reason for check: result of addition must fit in a 32-bits machine integer]' \
   '[provers gave up before completing the proof]'
echo "Summary logged in /tmp/gnatprove.out")
diff_expect "a different operand stays NEW whatever its status" 1 "cannot prove upper bound for Index + 2 [reason" \
   "$C4" common

#  Not merged: a counter-example value with parentheses is kept (a NEW at worst, never a merge).
C5="$WORK/diff-c5"
diff_repo "$C5"
write_baseline "$C5" common <<'EOF'
common|aclida-x.adb|check|medium|overflow check might fail, cannot prove upper bound for Index + 1
EOF
write_capture "$C5" common < <(printf '%s %s\n' \
   'libs/common/src/aclida-x.adb:12:3: medium: overflow check might fail, cannot prove upper bound for Index + 1' \
   '(e.g. when Natural (Index) = 3) [provers gave up before completing the proof]'
echo "Summary logged in /tmp/gnatprove.out")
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

# ---------------------------------------------------------------------------
#  tools/prove.sh captures, end to end: a fixture repository (libs/common, libs/cli depending on
#  common), the proof scripts, and an alr stub that plays gnatprove. The stub analyses the units of
#  its `-u` list (or every source when there is none), writes the report and the .spark/.ali files,
#  prints each analysed unit's diagnostics from $STUB_DIAG/<base>.diag, and aborts when STUB_FAIL=1.
#  `-- --clean` prints nothing and exits 0, like gnatprove's clean. The namespace is "unknown".
# ---------------------------------------------------------------------------

#  px_repo ROOT: the scripts and the crate skeleton, with no captures and no diagnostics.
px_repo() {
   mkdir -p "$1/tools/proof_baseline" "$1/libs/common/src" "$1/libs/common/config" \
      "$1/libs/cli/config" "$1/bin" "$1/diag"
   cp "$REPO_ROOT/tools/prove.sh" "$REPO_ROOT/tools/prove_lib.sh" "$REPO_ROOT/tools/prove_findings.sh" \
      "$REPO_ROOT/tools/prove_diff.sh" "$REPO_ROOT/tools/stack_limit.sh" "$1/tools/"
   : >"$1/libs/common/src/a.adb"
   : >"$1/libs/common/src/b.adb"
   : >"$1/libs/common/config/aclida_common_config.gpr"
   : >"$1/libs/cli/config/aclida_cli_config.gpr"
   printf 'with "aclida_common.gpr";\n' >"$1/libs/cli/aclida_cli.gpr"
   cat >"$1/bin/alr" <<'STUB'
#!/usr/bin/env bash
# alr stub (test fixture): gprls lists the sources; gnatprove plays the analysis.
case "$*" in
   *--version*) exit 0 ;;
   *gprls*)
      for src in $STUB_SOURCES; do printf '%s\n' "$src"; done
      exit 0
      ;;
   *gnatprove*)
      case " $* " in *" --clean "*) exit 0 ;; esac
      units=()
      want=0
      for arg in "$@"; do
         case "$arg" in
            -u) want=1 ;;
            -*) want=0 ;;
            *) [ "$want" = 1 ] && units+=("$arg") ;;
         esac
      done
      mkdir -p obj/gnatprove
      crate="$(basename "$PWD")"
      #  STUB_FAIL: every analysis aborts; STUB_FAIL_CRATE=<crate>: only that crate's does.
      if [ "${STUB_FAIL:-0}" = 1 ] || [ "${STUB_FAIL_CRATE:-}" = "$crate" ]; then
         echo "gnatprove: internal error" >&2
         exit 1
      fi
      #  STUB_NO_PHASE: the run finishes without its analysis phase (an invalid capture).
      [ "${STUB_NO_PHASE:-0}" = 1 ] || echo "Phase 3 of 3: flow analysis and proof ..."
      if [ "${#units[@]}" -eq 0 ]; then
         for diag in "$STUB_DIAG/$crate"/*.diag; do
            [ -f "$diag" ] && cat "$diag"
         done
      else
         for unit in "${units[@]}"; do
            : >"obj/gnatprove/${unit%.ad?}.spark"
            [ -f "$STUB_DIAG/$crate/${unit%.ad?}.diag" ] && cat "$STUB_DIAG/$crate/${unit%.ad?}.diag"
         done
      fi
      : >obj/gnatprove/all.ali
      echo "summary" >obj/gnatprove/gnatprove.out
      echo "Summary logged in $PWD/obj/gnatprove/gnatprove.out"
      #  STUB_RED_CRATE: this crate's analysis completes but reports failures (exit 1).
      if [ "${STUB_RED_CRATE:-}" = "$crate" ]; then
         exit 1
      fi
      exit 0
      ;;
esac
exit 0
STUB
   chmod +x "$1/bin/alr"
}

#  px_run ROOT ARGS...: prove.sh with the stub on PATH and the cache under ROOT.
px_run() {
   local root="$1"
   shift
   STUB_SOURCES="$root/libs/common/src/a.adb $root/libs/common/src/b.adb ${PX_EXTRA_SOURCES-}" STUB_DIAG="$root/diag" \
      STUB_RED_CRATE="${RED_CRATE-}" PATH="$root/bin:$PATH" PROOF_CACHE_DIR="$root/cache" \
      bash "$root/tools/prove.sh" "$@" >/dev/null 2>&1
}

#  px_run_fail ROOT ARGS...: px_run with the analysis aborting; px_failed: it must exit non-zero.
px_run_fail() {
   STUB_FAIL=1 px_run "$@"
}
px_failed() {
   ! px_run_fail "$@"
}

#  px_diag ROOT CRATE UNIT < DIAGNOSTICS: the diagnostics the stub prints for the unit (base name)
#  of the crate.
px_diag() {
   mkdir -p "$1/diag/$2"
   cat >"$1/diag/$2/$3.diag"
}

#  px_count DIR: the number of *.txt files in DIR (0 when there are none).
px_count() {
   local n=0 file
   for file in "$1"/*.txt; do
      [ -f "$file" ] && n=$((n + 1))
   done
   echo "$n"
}

#  Partial captures of a crate are one file per selection under partial/; the namespace is "unknown".
PCAP() { echo "$1/cache/unknown/$2"; }

#  P1: two consecutive --unit runs: BOTH captures are compared; the NEW finding of the first unit
#  must be reported, although the second run analysed a clean unit.
P1="$WORK/px-p1"
px_repo "$P1"
write_baseline "$P1" common </dev/null
px_diag "$P1" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
px_run "$P1" --unit "$P1/libs/common/src/a.adb" common
px_run "$P1" --unit "$P1/libs/common/src/b.adb" common
ensure "two --unit runs leave two partial captures" test "$(px_count "$(PCAP "$P1" common)/partial")" -eq 2
diff_expect "two consecutive --unit runs: the first unit's NEW finding is reported" 1 \
   "common|a.adb|check|medium|assertion might fail" "$P1" common

#  P2: a full run replaces the full capture and clears the partial captures: the diagnostics of the
#  partial run are gone, and the comparison sees only the full run.
px_diag "$P1" common a </dev/null
px_run "$P1" common
ensure "a full run clears the partial captures" test "$(px_count "$(PCAP "$P1" common)/partial")" -eq 0
ensure "a full run writes last-run.txt" test -f "$(PCAP "$P1" common)/last-run.txt"
diff_expect "after a full run the cleared partial capture is no longer compared: ok" 0 \
   "no new finding in common" "$P1" common

#  P3: a failed full run leaves no capture: prove_diff fails for the crate and names it.
P3="$WORK/px-p3"
px_repo "$P3"
write_baseline "$P3" common </dev/null
px_run "$P3" common
ensure "the first full run publishes last-run.txt" test -f "$(PCAP "$P3" common)/last-run.txt"
ensure "a failed full run exits non-zero" px_failed "$P3" common
ensure "a failed full run leaves no stale last-run.txt" test ! -e "$(PCAP "$P3" common)/last-run.txt"
diff_expect "failed full run: prove_diff fails for the crate, naming it" 1 \
   "prove_diff: common: FAIL — its last run did not analyse" "$P3" common

#  P4: a failed partial run marks the crate; a later clean partial run does not clear the mark.
P4="$WORK/px-p4"
px_repo "$P4"
write_baseline "$P4" common </dev/null
px_run "$P4" --unit "$P4/libs/common/src/a.adb" common
ensure "a failed --unit run exits non-zero" px_failed "$P4" --unit "$P4/libs/common/src/b.adb" common
diff_expect "failed --unit run: prove_diff fails for the crate, naming it" 1 \
   "prove_diff: common: FAIL — its last run did not analyse" "$P4" common
diff_expect "--update-baseline refuses a crate whose last run failed" 1 \
   "prove_diff: common: FAIL — its last run did not analyse" "$P4" --update-baseline common

#  P5: a dependency run publishes its capture, like a direct run.
P5="$WORK/px-p5"
px_repo "$P5"
px_run "$P5" cli
ensure "the dependency run of common publishes its capture" test -f "$(PCAP "$P5" common)/last-run.txt"
ensure "the dependency capture is a full run" grep -qx '#scope=full' "$(PCAP "$P5" common)/last-run.txt"

#  P6: a --clean run analyses nothing and changes no capture.
P6="$WORK/px-p6"
px_repo "$P6"
write_baseline "$P6" common </dev/null
px_run "$P6" common
px_run "$P6" common -- --clean
ensure "a --clean run keeps last-run.txt" test -f "$(PCAP "$P6" common)/last-run.txt"
ensure "a --clean run sets no failed marker" test ! -e "$(PCAP "$P6" common)/failed"

#  P7: a baseline is rewritten from a full run only: partial captures since the last full run refuse it.
P7="$WORK/px-p7"
px_repo "$P7"
write_baseline "$P7" common </dev/null
px_run "$P7" common
px_run "$P7" --unit "$P7/libs/common/src/a.adb" common
diff_expect "--update-baseline refuses to rewrite from a partial state" 1 \
   "prove_diff: common: partial captures exist since the last full run — refusing to rewrite the baseline" \
   "$P7" --update-baseline common

#  px_log ROOT ARGS...: prove.sh as px_run, with its output (stdout and stderr) on stdout.
px_log() {
   local root="$1"
   shift
   STUB_SOURCES="$root/libs/common/src/a.adb $root/libs/common/src/b.adb ${PX_EXTRA_SOURCES-}" STUB_DIAG="$root/diag" \
      STUB_RED_CRATE="${RED_CRATE-}" PATH="$root/bin:$PATH" PROOF_CACHE_DIR="$root/cache" \
      bash "$root/tools/prove.sh" "$@" 2>&1
}

#  F1: a red dependency is a failure of the run, even when the crate proved after it is green.
#  Its analysis completes (its capture is published) and its findings are compared with its own
#  baseline by prove-diff; the run itself exits non-zero, naming the dependency.
P8="$WORK/px-p8"
px_repo "$P8"
write_baseline "$P8" common </dev/null
px_diag "$P8" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
RED_CRATE=common px_log "$P8" cli >"$P8/red.log"
red_rc=$?
ensure "F1: a red dependency makes prove.sh cli exit non-zero" test "$red_rc" -ne 0
ensure "F1: the message names the dependency" grep -q 'prove.sh: dependency common of cli failed' "$P8/red.log"
ensure "F1: the summary names the dependency" grep -qx 'failed: common' "$P8/red.log"
ensure "F1: the cli proof itself is green" grep -q '^ok    cli ' "$P8/red.log"
ensure "F1: the red dependency publishes its capture" test -f "$(PCAP "$P8" common)/last-run.txt"
diff_expect "F1: the red dependency is compared against its own baseline" 1 \
   "prove_diff: common: FAIL — 1 NEW finding(s)" "$P8" common

#  F1 guard: a dependency chain with no red member exits zero.
P9="$WORK/px-p9"
px_repo "$P9"
ensure "F1 guard: a clean dependency chain exits zero" px_run "$P9" cli

# ---------------------------------------------------------------------------
#  Exit status and wording of tools/prove.sh: a partial selection (--unit, --subp) passes only
#  when its units have no finding; a full run keeps its exit status and only its wording changes.
#  Each case asserts the exit status AND the text. Output of px_log goes to PX_OUT.
# ---------------------------------------------------------------------------

#  px_expect NAME ROOT WANT_RC WANT_TEXT ARGS...: prove.sh exits WANT_RC, its output contains
#  WANT_TEXT (when not empty) and not NOT_TEXT (when that prefix variable is set).
px_expect() {
   local name="$1" root="$2" want_rc="$3" want_text="$4" not_text="${NOT_TEXT-}" rc
   shift 4
   case_no=$((case_no + 1))
   PX_OUT="$(px_log "$root" "$@")"
   rc=$?
   if [ "$rc" -eq "$want_rc" ] && { [ -z "$want_text" ] || grep -qF -- "$want_text" <<<"$PX_OUT"; } &&
      { [ -z "$not_text" ] || ! grep -qF -- "$not_text" <<<"$PX_OUT"; }; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name: rc=$rc (want $want_rc), want '$want_text', not '$not_text'"
      printf '     | %s\n' "$PX_OUT"
      failures=$((failures + 1))
   fi
}

#  U1: a unit without finding passes, and says so.
U1="$WORK/pu-1"
px_repo "$U1"
write_baseline "$U1" common </dev/null
NOT_TEXT="analysis complete" px_expect "U1: --unit with no finding exits 0 and says all proved" \
   "$U1" 0 "all proved: common" --unit "$U1/libs/common/src/a.adb" common

#  U2: a unit whose only finding the baseline records: exit 1, never "all proved", and the line
#  that says the findings are the known ones.
U2="$WORK/pu-2"
px_repo "$U2"
write_baseline "$U2" common <<'EOF'
common|a.adb|check|medium|assertion might fail
EOF
px_diag "$U2" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
NOT_TEXT="all proved" px_expect "U2: --unit with a baselined finding exits 1 (findings = baseline)" \
   "$U2" 1 "findings = baseline (1 known); run gmake prove-diff for the verdict" \
   --unit "$U2/libs/common/src/a.adb" common
ensure "U2: the summary says analysis complete, with the counts" \
   grep -qx 'analysis complete: common: 0 errors, 1 unproved checks' <<<"$PX_OUT"

#  U3: a unit with a finding the baseline does not record: exit 1, and the NEW line.
U3="$WORK/pu-3"
px_repo "$U3"
write_baseline "$U3" common </dev/null
px_diag "$U3" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
px_expect "U3: --unit with a new finding exits 1 (NEW findings vs baseline)" \
   "$U3" 1 "NEW findings vs baseline: 1 (0 known); run gmake prove-diff" --unit "$U3/libs/common/src/a.adb" common

#  U4: two occurrences, one known: exactly one NEW, one known (the multiset, not the set).
U4="$WORK/pu-4"
px_repo "$U4"
write_baseline "$U4" common <<'EOF'
common|a.adb|check|medium|assertion might fail
EOF
px_diag "$U4" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers gave up before completing the proof]
libs/common/src/a.adb:9:4: medium: index check might fail (step limit reached)
EOF
px_expect "U4: one known and one new finding: NEW 1 (1 known)" \
   "$U4" 1 "NEW findings vs baseline: 1 (1 known); run gmake prove-diff" --unit "$U4/libs/common/src/a.adb" common

#  U5: an analysis that fails (the tool exits non-zero): exit 1, FAIL on the crate.
U5="$WORK/pu-5"
px_repo "$U5"
write_baseline "$U5" common </dev/null
STUB_FAIL=1 px_expect "U5: a failed analysis under --unit exits 1" \
   "$U5" 1 "FAIL  common" --unit "$U5/libs/common/src/a.adb" common

#  U6: an invalid capture (the run ends before its analysis phase): exit 1, even with no finding.
U6="$WORK/pu-6"
px_repo "$U6"
write_baseline "$U6" common </dev/null
STUB_NO_PHASE=1 px_expect "U6: a --unit run without its analysis phase exits 1" \
   "$U6" 1 "FAIL  common" --unit "$U6/libs/common/src/a.adb" common

#  U7: no baseline for the crate: the finding is reported as unknown, and the baseline path is named.
U7="$WORK/pu-7"
px_repo "$U7"
px_diag "$U7" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
px_expect "U7: --unit with no baseline file says so and exits 1" \
   "$U7" 1 "no baseline at tools/proof_baseline/common.txt: none of the 1 finding(s) is known to it" \
   --unit "$U7/libs/common/src/a.adb" common

#  U8: --subp: the same rule as --unit (clean passes, baselined finding fails).
U8="$WORK/pu-8"
px_repo "$U8"
write_baseline "$U8" common </dev/null
NOT_TEXT="analysis complete" px_expect "U8: --subp with no finding exits 0 and says all proved" \
   "$U8" 0 "all proved: common" --subp "$U8/libs/common/src/a.adb:3" common
U9="$WORK/pu-9"
px_repo "$U9"
write_baseline "$U9" common <<'EOF'
common|a.adb|check|medium|assertion might fail
EOF
px_diag "$U9" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
px_expect "U9: --subp with a baselined finding exits 1" \
   "$U9" 1 "findings = baseline (1 known)" --subp "$U9/libs/common/src/a.adb:3" common

#  U10: a `--clean` partial run analyses nothing, so it cannot pass.
U10="$WORK/pu-10"
px_repo "$U10"
write_baseline "$U10" common </dev/null
px_expect "U10: --unit -- --clean exits 1 (nothing analysed)" \
   "$U10" 1 "FAIL  common" --unit "$U10/libs/common/src/a.adb" common -- --clean

#  U11: a file the crate's project does not own is not analysed: a failure, not a clean unit.
U11="$WORK/pu-11"
px_repo "$U11"
write_baseline "$U11" common </dev/null
mkdir -p "$U11/libs/common/tests"
: >"$U11/libs/common/tests/t.adb"
px_expect "U11: --unit on a file outside the project exits 1" \
   "$U11" 1 "not a source of the crate's project" --unit "$U11/libs/common/tests/t.adb" common

#  U12: a full run keeps its exit status with findings (the baseline decides): 0, and the wording
#  is "analysis complete", never "all proved".
U12="$WORK/pu-12"
px_repo "$U12"
write_baseline "$U12" common <<'EOF'
common|a.adb|check|medium|assertion might fail
EOF
px_diag "$U12" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
NOT_TEXT="all proved" px_expect "U12: a full run with findings exits 0 and says analysis complete" \
   "$U12" 0 "analysis complete: common: 0 errors, 1 unproved checks" common

#  U13: a full run with no finding: exit 0, all proved.
U13="$WORK/pu-13"
px_repo "$U13"
write_baseline "$U13" common </dev/null
px_expect "U13: a full run with no finding exits 0 and says all proved" \
   "$U13" 0 "all proved: common" common

#  U14: a full run with --clean analyses nothing: exit 0 as before, and never "all proved".
U14="$WORK/pu-14"
px_repo "$U14"
NOT_TEXT="all proved" px_expect "U14: a full -- --clean run exits 0 and says no analysis" \
   "$U14" 0 "no analysis: clean only" common -- --clean

#  px_git ROOT: make ROOT a git repository and commit every file of it (the base of --changed).
px_git() {
   git -C "$1" init -q &&
      git -C "$1" add -A &&
      git -C "$1" -c user.name=test -c user.email=test@invalid.example -c commit.gpgsign=false \
         commit -qm base
}

#  C0: --changed with nothing changed under libs/: exit 0, no analysis.
C0="$WORK/pc-0"
px_repo "$C0"
px_git "$C0"
NOT_TEXT="all proved" px_expect "C0: --changed with no change exits 0 and says no analysis" \
   "$C0" 0 "no analysis: no Ada source changed" --changed "$(git -C "$C0" rev-parse HEAD)"

#  C1: --changed on a change to tests only: exit 0, no analysis, gnatprove never runs (no -u).
C1="$WORK/pc-1"
px_repo "$C1"
write_baseline "$C1" common </dev/null
mkdir -p "$C1/libs/common/tests"
: >"$C1/libs/common/tests/t.adb"
px_git "$C1"
C1_BASE="$(git -C "$C1" rev-parse HEAD)"
echo "-- test change" >"$C1/libs/common/tests/t.adb"
NOT_TEXT="all proved" px_expect "C1: --changed on a tests-only change exits 0 and says no analysis" \
   "$C1" 0 "no analysis: no Ada source changed" --changed "$C1_BASE"
ensure "C1: gnatprove did not run (no obj/ tree)" test ! -e "$C1/libs/common/obj"
ensure "C1: no capture is published" test ! -e "$(PCAP "$C1" common)"

#  C2: --changed on a source with a finding the baseline records: exit 1 (findings = baseline),
#  the analysis is complete, and the selection's partial capture is published.
C2="$WORK/pc-2"
px_repo "$C2"
write_baseline "$C2" common <<'EOF'
common|a.adb|check|medium|assertion might fail
EOF
px_diag "$C2" common a <<'EOF'
libs/common/src/a.adb:3:4: medium: assertion might fail [provers reached step limit before completing the proof]
EOF
px_git "$C2"
C2_BASE="$(git -C "$C2" rev-parse HEAD)"
echo "-- source change" >>"$C2/libs/common/src/a.adb"
NOT_TEXT="all proved" px_expect "C2: --changed with a baselined finding exits 1 (findings = baseline)" \
   "$C2" 1 "findings = baseline (1 known); run gmake prove-diff for the verdict" --changed "$C2_BASE"
ensure "C2: the summary says analysis complete, with the counts" \
   grep -qx 'analysis complete: common: 0 errors, 1 unproved checks' <<<"$PX_OUT"
ensure "C2: one partial capture is published for the selection" \
   test "$(px_count "$(PCAP "$C2" common)/partial")" -eq 1

#  C3: --changed over two crates, one whose analysis fails: exit 1, the other still analysed.
C3="$WORK/pc-3"
px_repo "$C3"
mkdir -p "$C3/libs/cli/src"
: >"$C3/libs/cli/src/c.adb"
px_git "$C3"
C3_BASE="$(git -C "$C3" rev-parse HEAD)"
echo "-- source change" >>"$C3/libs/common/src/a.adb"
echo "-- source change" >>"$C3/libs/cli/src/c.adb"
PX_EXTRA_SOURCES="$C3/libs/cli/src/c.adb" STUB_FAIL_CRATE=cli px_expect \
   "C3: --changed with one crate in tool error exits 1" "$C3" 1 "FAIL  cli" --changed "$C3_BASE"
ensure "C3: the other crate is analysed first (ok common)" grep -q '^ok    common ' <<<"$PX_OUT"
ensure "C3: the summary names the failed crate only" grep -qx 'failed: cli' <<<"$PX_OUT"

# ---------------------------------------------------------------------------
#  VC generation (prove_generation in prove_lib.sh, cache_generation in prove.sh): the VC cache
#  lives under vc/<generation>/, the generation follows the toolchain and the --memlimit, and an
#  unresolvable toolchain runs uncached with one message. The fixture's alr resolves `which`
#  under $FAKE_TOOLS/bin; the install layout (bin/, libexec/spark/...) is the real one.
# ---------------------------------------------------------------------------
GT="$WORK/gt"
#  A host without flock (stock macOS): prove.sh then runs uncached, so the cache cases could not
#  run at all. A no-op flock stands in (every run here is sequential), and the two cases that need
#  a real lock holder (F2) are skipped. TEST_PRETEND_NO_FLOCK=1 forces this mode on any host.
HAVE_FLOCK=1
if [ -n "${TEST_PRETEND_NO_FLOCK:-}" ] || ! command -v flock >/dev/null 2>&1; then
   HAVE_FLOCK=0
   mkdir -p "$WORK/flock-noop"
   printf '#!/bin/sh\nexit 0\n' >"$WORK/flock-noop/flock"
   chmod +x "$WORK/flock-noop/flock"
   PATH="$WORK/flock-noop:$PATH"
   echo "note: no flock on this host: a no-op flock stands in; the F2 lock-holder cases are skipped"
fi
#  A fixed VC key for the fake cache (40 hex, the shape of the wrapper's SHA-1 names); no sha1sum.
MC_KEY=0f1e2d3c4b5a69788796a5b4c3d2e1f00f1e2d3c
mkdir -p "$GT/tools" "$GT/libs/common/config" "$GT/libs/cli" "$GT/bin"
cp "$REPO_ROOT"/tools/prove.sh "$REPO_ROOT"/tools/prove_lib.sh "$REPO_ROOT"/tools/prove_findings.sh \
   "$REPO_ROOT"/tools/stack_limit.sh "$GT/tools/"
: >"$GT/libs/common/config/aclida_common_config.gpr"
cat >"$GT/bin/alr" <<'STUB'
#!/usr/bin/env bash
# alr stub: `exec -- which NAME` prints $FAKE_TOOLS/bin/NAME when it exists; `exec -- <prover>
# -P ...` plays an analysis that writes $STUB_WRITE/gnatprove/gnatprove.out (default: ./obj) and
# one unit.ali, so that a dependent crate sees its dependency as proved.
MC_KEY=0f1e2d3c4b5a69788796a5b4c3d2e1f00f1e2d3c
case "$*" in
   *"which "*)
      name="${!#}"
      if [ -n "${FAKE_TOOLS:-}" ] && [ -f "$FAKE_TOOLS/bin/$name" ]; then
         echo "$FAKE_TOOLS/bin/$name"
         exit 0
      fi
      exit 1
      ;;
   *--version*) exit 0 ;;
   exec*" -P "*)
      echo "Phase 3 of 3: flow analysis and proof ..."
      [ -n "${STUB_ARGS_LOG:-}" ] && printf '%s\n' "$*" >>"$STUB_ARGS_LOG"
      #  Fake VC cache (--memcached-server=file:DIR): the key MC_KEY is replayed when DIR holds it;
      #  otherwise one prover run is counted in $STUB_COUNTER and $STUB_PAYLOAD is stored under it.
      mc=""
      for arg in "$@"; do
         case "$arg" in
            --memcached-server=file:*) mc="${arg#--memcached-server=file:}" ;;
         esac
      done
      if [ -n "$mc" ] && [ ! -f "$mc/$MC_KEY" ]; then
         if [ -n "${STUB_COUNTER:-}" ]; then
            n="$(cat "$STUB_COUNTER" 2>/dev/null || echo 0)"
            echo $((n + 1)) >"$STUB_COUNTER"
         fi
         if [ -n "${STUB_PAYLOAD:-}" ]; then cp "$STUB_PAYLOAD" "$mc/$MC_KEY"; fi
      fi
      out="${STUB_WRITE:-$PWD/obj}"
      mkdir -p "$out/gnatprove"
      echo "summary" >"$out/gnatprove/gnatprove.out"
      : >"$out/gnatprove/unit.ali"
      exit 0
      ;;
esac
exit 0
STUB
chmod +x "$GT/bin/alr"
#  A toolchain laid out like a gnatprove install: bin/ for the solvers, libexec/spark/ for the
#  wrapper, gnatwhy3 and the Why3 drivers. TAG makes its binaries differ from another one's.
make_toolchain() { # DIR TAG
   local d="$1" f
   mkdir -p "$d/bin" "$d/libexec/spark/bin" "$d/libexec/spark/share/why3/drivers"
   for f in "$d/bin/gnatprove" "$d/bin/alt-ergo" "$d/bin/cvc5" "$d/bin/z3" \
      "$d/libexec/spark/bin/gnatwhy3" "$d/libexec/spark/bin/spark_memcached_wrapper" \
      "$d/libexec/spark/bin/alt-ergo" "$d/libexec/spark/bin/cvc5" "$d/libexec/spark/bin/z3"; do
      echo "$2 $f" >"$f"
   done
   echo "driver $2" >"$d/libexec/spark/share/why3/drivers/z3.drv"
}
make_toolchain "$GT/fake" one
make_toolchain "$GT/fake-other" two
mkdir -p "$GT/obj"
#  One FULL run of common under the fixture toolchain (GT_FAKE), cache root GT_CACHE, cache mode
#  GT_PC (default on). Its stdout is the ok/FAIL line; its stderr is the caller's to judge.
# shellcheck disable=SC2329  # invoked through expect
gen_run() { # [-- GNATPROVE_ARGS...]
   PATH="$GT/bin:$PATH" PROOF_CACHE="${GT_PC:-on}" PROOF_CACHE_DIR="${GT_CACHE:-$GT/cache}" \
      FAKE_TOOLS="${GT_FAKE-$GT/fake}" STUB_WRITE="$GT/libs/common/obj" \
      bash "$GT/tools/prove.sh" common "$@"
}
# shellcheck disable=SC2120,SC2329  # invoked through expect, and directly without arguments
gen_out() { gen_run "$@" | grep -E '^(ok|FAIL) ' | sed 's/ (.*//'; return "${PIPESTATUS[0]}"; }
#  The generation the lib computes for the default memlimit under a given toolchain.
gen_of() { # FAKE_TOOLS_DIR [MEMLIMIT]
   PATH="$GT/bin:$PATH" FAKE_TOOLS="$1" prove_generation "$GT" "${2:-default}"
}
GEN="$(gen_of "$GT/fake")"
WANT_ERR="" expect "generation: a run under the toolchain writes vc/<generation>/" 0 "ok    common" -- gen_out
ensure "generation: the directory is p<policy>-<16 hex>" \
   grep -qxE "p${PROOF_CACHE_POLICY}-[0-9a-f]{16}" <<<"$GEN"
expect "generation: vc/<generation> exists under the crate cache" 0 \
   "$GT/cache/unknown/common/vc/$GEN" -- ls -d "$GT/cache/unknown/common/vc/$GEN"
ensure "generation: another toolchain gets another generation" \
   test "$(gen_of "$GT/fake-other")" != "$GEN"
ensure "generation: another --memlimit gets another generation" \
   test "$(gen_of "$GT/fake" 30)" != "$GEN"
#  A run with --memlimit=30 writes into the generation of that limit, not the default one.
GEN30="$(gen_of "$GT/fake" 30)"
expect "generation: --memlimit=30 run writes vc/<generation of 30>" 0 "ok    common" -- \
   gen_out -- --memlimit=30
ensure "generation: the --memlimit=30 generation directory exists" \
   test -d "$GT/cache/unknown/common/vc/$GEN30"
#  Unresolvable toolchain: the run proceeds uncached, names the missing piece once, creates no vc/.
WANT_ERR="cannot fingerprint the prover toolchain (gnatprove); running without the VC cache" \
   GT_FAKE="$GT/none" GT_CACHE="$GT/cache-none" expect \
   "generation: no toolchain runs uncached with one message" 0 "ok    common" -- gen_out
ensure "generation: the uncached run creates no vc/ directory" \
   test ! -d "$GT/cache-none/unknown/common/vc"
#  PROOF_CACHE=off never fingerprints: no message.
GT_PC=off GT_FAKE="$GT/none" GT_CACHE="$GT/cache-off" expect \
   "generation: PROOF_CACHE=off is silent about the toolchain" 0 "ok    common" -- gen_out
#  A solver that is only under libexec (not on PATH) still keys the run: its copy is hashed.
make_toolchain "$GT/fake-lo" libexec-only
rm -f "$GT/fake-lo/bin/alt-ergo" "$GT/fake-lo/bin/cvc5"
GT_FAKE="$GT/fake-lo" GT_CACHE="$GT/cache-lo" expect \
   "generation: a solver only under libexec still keys the run" 0 "ok    common" -- gen_out
ensure "generation: that run's directory is keyed by the libexec solver" \
   test -d "$GT/cache-lo/unknown/common/vc/$(gen_of "$GT/fake-lo")"
#  A solver found in neither place: the run is uncached, and the message names it.
make_toolchain "$GT/fake-none" none
rm -f "$GT/fake-none/bin/z3" "$GT/fake-none/libexec/spark/bin/z3"
WANT_ERR="cannot fingerprint the prover toolchain (z3); running without the VC cache" \
   GT_FAKE="$GT/fake-none" GT_CACHE="$GT/cache-z3" expect \
   "generation: a missing solver is named and the run is uncached" 0 "ok    common" -- gen_out
#  G1: a hash that fails for ONE element (here a Why3 driver) fails the whole fingerprint: the run is
#  uncached and the message names the piece. A stub sha256sum fails on any file named bad.drv and
#  hashes the others with the host's tool (sha256sum, else shasum -a 256 as on macOS).
mkdir -p "$WORK/sha-fail"
if command -v sha256sum >/dev/null 2>&1; then SHA_REAL="$(command -v sha256sum)"; else SHA_REAL="shasum -a 256"; fi
cat >"$WORK/sha-fail/sha256sum" <<STUB
#!/usr/bin/env bash
case "\${1:-}" in *bad.drv) exit 1 ;; esac
exec $SHA_REAL "\$@"
STUB
chmod +x "$WORK/sha-fail/sha256sum"
make_toolchain "$GT/fake-hash" one
echo "driver that cannot be hashed" >"$GT/fake-hash/libexec/spark/share/why3/drivers/bad.drv"
# shellcheck disable=SC2329  # invoked through expect
gen_status() { PATH="$WORK/sha-fail:$PATH" gen_of "$GT/fake-hash" >/dev/null; }
WANT_ERR="Why3 drivers" expect "G1: a driver that cannot be hashed fails the generation" 1 "" -- gen_status
WANT_ERR="cannot fingerprint the prover toolchain (Why3 drivers" PATH="$WORK/sha-fail:$PATH" \
   GT_FAKE="$GT/fake-hash" GT_CACHE="$GT/cache-hash" expect \
   "G1: a driver that cannot be hashed runs uncached with one message" 0 "ok    common" -- gen_out
ensure "G1: that run creates no vc/ directory" test ! -d "$GT/cache-hash/unknown/common/vc"

# ---------------------------------------------------------------------------
#  PROOF_CACHE=refresh and the value of PROOF_CACHE: refresh empties only the current generation
#  of the crate the run names; another generation, another crate and a shared root are safe.
# ---------------------------------------------------------------------------
GT_CACHE="$GT/cache"
GT_PC=on expect "refresh: setup run proves common under the current generation" 0 "ok    common" -- gen_out
CUR="$GT/cache/unknown/common/vc/$GEN"
OTHER_GEN="$GT/cache/unknown/common/vc/p2-0000000000000000"
CLI_VC="$GT/cache/unknown/cli/vc/$GEN"
mkdir -p "$OTHER_GEN" "$CLI_VC"
echo s >"$CUR/sentinel"
echo s >"$OTHER_GEN/sentinel"
echo s >"$CLI_VC/sentinel"
GT_PC=refresh expect "refresh: the run that names common says so and proves it" 0 "ok    common" -- \
   gen_out
expect "refresh: common's current generation was emptied" 0 "" -- test ! -e "$CUR/sentinel"
expect "refresh: another generation of common is kept" 0 "" -- test -f "$OTHER_GEN/sentinel"
expect "refresh: another crate's cache is kept" 0 "" -- test -f "$CLI_VC/sentinel"
ensure "refresh: no .refresh* directory is left behind" \
   test -z "$(find "$GT/cache/unknown/common/vc" -maxdepth 1 -name '.refresh*' 2>/dev/null)"
#  A refusal: refresh deletes, so it never runs against a root outside this repository.
GT_PC=refresh GT_CACHE="$WORK/shared-cache" WANT_ERR="refuses PROOF_CACHE_DIR outside the repository" \
   expect "refresh: an out-of-repository PROOF_CACHE_DIR is refused (exit 2)" 2 "" -- gen_out
expect "refresh: the refused root is not created" 0 "" -- test ! -e "$WORK/shared-cache"
GT_PC=bogus WANT_ERR="PROOF_CACHE must be on, off or refresh (got 'bogus')" \
   expect "PROOF_CACHE: an unknown value is an invalid invocation (exit 2)" 2 "" -- gen_out

# ---------------------------------------------------------------------------
#  VC admission (prove_cache_admitted, prove_cache_scrub in prove_lib.sh). One complete proved
#  answer is kept; JSON, empty output, a non-answer, an error or two answers are refused. The
#  fixtures are reduced copies of the shapes of real entries.
# ---------------------------------------------------------------------------
AD="$WORK/adm"
mkdir -p "$AD"
printf 'unsat\n(:max-memory   17.27\n :memory       17.27\n :rlimit-count 6879\n :total-time   0.01)\n' >"$AD/z3-unsat"
printf 'unsat\nglobal::totalTime = 101ms\nsmt::SolverEngine::simplifiedToFalse = 1\n' >"$AD/cvc5-unsat"
printf 'File "/tmp/why_1.psmt2", line 3, characters 1-12: Valid (0.02) (20 steps) (goal g_1)\n' \
   >"$AD/alt-valid"
printf '{"results":[],"timings":{"gnatwhy3.regis":0.1}}\n' >"$AD/json"
: >"$AD/empty"
printf 'z3: error while loading shared libraries: libstdc++.so.6: failed to map segment\n' >"$AD/crash"
printf 'unknown\n(:added-eqs 46333)\n' >"$AD/unknown"
printf 'sat\n(\n; cardinality of us_private is 1\n)\n' >"$AD/sat"
printf 'unsat\n(error "cannot get model")\n' >"$AD/unsat-then-error"
printf 'unsat\nunsat\n' >"$AD/two-answers"
printf 'unsat\nsat\n' >"$AD/unsat-then-sat"
printf 'timeout\n' >"$AD/timeout"
printf 'interrupted by timeout\n' >"$AD/interrupted"
printf 'Killed\n' >"$AD/killed"
printf '; File "/tmp/why_1.psmt2", line 1, characters 1-12: Valid (0.02) (20 steps)\n\nunsat' \
   >"$AD/valid-then-unsat"
#  Accepted forms (A-Cache-Q2): Z = unsat + one z3 statistics block; W = z3 warnings, then Z;
#  C1 = unsat, the cvc5 get-info error, cvc5 statistics; C3 = alt-ergo valid line, then unsat.
WARN='WARNING: (1,2): pattern does not contain all quantified variables.'
CVC_ERR='(error "Can'"'"'t get-info :reason-unknown when the last result wasn'"'"'t unknown!")'
VALID='; File "/tmp/why_1.psmt2", line 3, characters 1-12: Valid (0.02) (20 steps) (goal g_1)'
printf 'unsat\n(:total-time 0.01)\n' >"$AD/z3-one-line"
printf 'unsat\n(:a 1\n :b 2)\n\n\n' >"$AD/z3-blank-tail"
printf '%s\n%s\nunsat\n(:a 1\n :b 2)\n' "$WARN" "$WARN" >"$AD/w-two-warnings"
printf '%s\nunsat\n(:a 1)\n\n' "$WARN" >"$AD/w-one-warning"
printf 'unsat\n%s\nglobal::totalTime = 101ms\ntheory::arrays::number of splits = 2\n\n' "$CVC_ERR" \
   >"$AD/c1-ok"
printf '\n\n%s\n\nunsat' "$VALID" >"$AD/c3-ok"
printf '%s\n\n\nunsat\n\n' "$VALID" >"$AD/c3-blank-between"
#  Refused, though each looks like part of an accepted answer: a shape the forms do not hold.
printf 'unsat\n' >"$AD/z3-no-block"
printf 'unsat\n%s\n(:a 1)\n' "$WARN" >"$AD/z3-warning-after"
printf 'unsat\n(:a 1\n :b 2\n' >"$AD/z3-truncated"
printf 'unsat\n(:a 1)\n(:b 2)\n' >"$AD/z3-two-blocks"
printf 'unsat\n(:a 1)\nnext line\n' >"$AD/z3-tail-text"
printf 'unsat\n(:a 1\nfoo\n :b 2)\n' >"$AD/z3-bad-line"
printf 'unsat\n(:a 1\n(error "x")\n :b 2)\n' >"$AD/z3-error-in-block"
printf 'WARNING: (1,2): pattern does not contain all quantified variables\nunsat\n(:a 1)\n' >"$AD/w-other-text"
printf 'WARNING: (1,x): pattern does not contain all quantified variables.\nunsat\n(:a 1)\n' >"$AD/w-bad-pos"
printf 'warning: (1,2): pattern does not contain all quantified variables.\nunsat\n(:a 1)\n' >"$AD/w-case"
printf '%s\nunsat\n(:a 1\n :b 2\n' "$WARN" >"$AD/w-truncated"
printf '%s\n' "$WARN" >"$AD/w-only"
printf '%s\nunknown\n(:a 1)\n' "$WARN" >"$AD/w-then-unknown"
printf '%s\nsat\n(:a 1)\n' "$WARN" >"$AD/w-then-sat"
printf '%s\ntimeout\n' "$WARN" >"$AD/w-then-timeout"
printf '%s\nz3: error while loading shared libraries\n' "$WARN" >"$AD/w-then-crash"
printf 'unsat\n(error "Cannot get-info :reason-unknown")\nglobal::totalTime = 1ms\n' >"$AD/c1-other-error"
printf 'unsat\n%s\n' "$CVC_ERR" >"$AD/c1-no-stats"
printf '%s\nglobal::totalTime = 1ms\n' "$CVC_ERR" >"$AD/c1-no-unsat"
printf 'unsat\n%s\nglobal::totalTime = 1ms\nstray text\n' "$CVC_ERR" >"$AD/c1-stray-line"
printf 'unsat\n%s\nglobal::totalTime = 1ms\n\nsmt::x = 1\n' "$CVC_ERR" >"$AD/c1-stats-after-blank"
printf 'unsat\n%s\nglobal::totalTime = 1ms\nunsat\n' "$CVC_ERR" >"$AD/c1-second-unsat"
printf 'unsat\n%s\n(error "cannot get model unless after a SAT or UNKNOWN response.")\nglobal::t = 1\n' \
   "$CVC_ERR" >"$AD/c2-error-after"
printf 'unsat\n(error "cannot get model unless after a SAT or UNKNOWN response.")\nglobal::t = 1\n' \
   >"$AD/c2-model-error"
printf 'unsat\n%s\nglobal::t = 1\n(define-fun value__size () Int 0)\n' "$CVC_ERR" >"$AD/c1-model"
printf '%s\n%s\nglobal::totalTime = 1ms\n' 'unknown' "$CVC_ERR" >"$AD/c1-unknown"
printf 'sat\n%s\nglobal::totalTime = 1ms\n' "$CVC_ERR" >"$AD/c1-sat"
printf '%s\nunsat\n' "$(printf '%s' "$VALID" | sed 's/Valid/Invalid/')" >"$AD/c3-invalid"
printf '%s\nunsat\n' "$(printf '%s' "$VALID" | sed "s/Valid (0.02) (20 steps)/I don't know (0.02) (20 steps)/")" \
   >"$AD/c3-dont-know"
printf '%s\n' "$VALID" >"$AD/c3-no-unsat"
printf '%s\n\nunsat\nunsat\n' "$VALID" >"$AD/c3-two-unsat"
printf '%s\n%s\nunsat\n' "$VALID" "$VALID" >"$AD/c3-two-valid"
printf 'unsat\n%s\n' "$VALID" >"$AD/c3-unsat-first"
printf '%s\nunsat\ntrailing\n' "$VALID" >"$AD/c3-tail-text"
printf '%s\nunsat\n' "$(printf '%s' "$VALID" | sed 's/ (goal g_1)//')" >"$AD/c3-no-goal"
printf '%s\nunsat\n' "$(printf '%s' "$VALID" | sed 's/^; //')" >"$AD/c3-no-semicolon"
printf '%s\nunknown\n' "$VALID" >"$AD/c3-then-unknown"
printf '%s\nsat\n' "$VALID" >"$AD/c3-then-sat"
printf '%s\ntimeout\n' "$VALID" >"$AD/c3-then-timeout"
printf '%s\nKilled\n' "$VALID" >"$AD/c3-then-crash"
printf '%s\n' "$(printf '%s' "$VALID" | sed 's/Valid/Invalid/')" >"$AD/c3-invalid-only"
for kept in z3-unsat z3-one-line z3-blank-tail w-two-warnings w-one-warning c1-ok c3-ok c3-blank-between; do
   expect "admission: $kept is admitted" 0 "" -- prove_cache_admitted "$AD/$kept"
done
expect "admission: the debug helper names form Z" 0 "z3_unsat_stats" -- prove_cache_form "$AD/z3-unsat"
expect "admission: the debug helper names form W" 0 "z3_warn_unsat_stats" -- prove_cache_form "$AD/w-one-warning"
expect "admission: the debug helper names form C1" 0 "cvc5_unsat_stats" -- prove_cache_form "$AD/c1-ok"
expect "admission: the debug helper names form C3" 0 "alt_ergo_valid" -- prove_cache_form "$AD/c3-ok"
for refused in cvc5-unsat alt-valid z3-no-block z3-warning-after z3-truncated \
   z3-two-blocks z3-tail-text z3-bad-line z3-error-in-block json empty crash unknown sat \
   unsat-then-error two-answers unsat-then-sat timeout interrupted killed valid-then-unsat \
   w-other-text w-bad-pos w-case w-truncated w-only w-then-unknown w-then-sat w-then-timeout w-then-crash \
   c1-other-error c1-no-stats c1-no-unsat c1-stray-line c1-stats-after-blank c1-second-unsat \
   c2-error-after c2-model-error c1-model c1-unknown c1-sat \
   c3-invalid c3-dont-know c3-no-unsat c3-two-unsat c3-two-valid c3-unsat-first c3-tail-text c3-no-goal \
   c3-no-semicolon c3-then-unknown c3-then-sat c3-then-timeout c3-then-crash c3-invalid-only; do
   expect "admission: $refused is refused" 1 "" -- prove_cache_admitted "$AD/$refused"
done
expect "admission: a missing file is refused" 1 "" -- prove_cache_admitted "$AD/absent"

#  Scrub: the refused hex-named entries go; the admitted one stays; a non-hex file is left alone.
SD="$WORK/scrub/p3-0123456789abcdef"
mkdir -p "$SD"
H_KEEP="$(printf '%040d' 1)"
H_JSON="$(printf '%064d' 2)"
H_EMPTY="$(printf '%040d' 3)"
H_ERROR="$(printf '%040d' 4)"
cp "$AD/z3-unsat" "$SD/$H_KEEP"
cp "$AD/json" "$SD/$H_JSON"
cp "$AD/empty" "$SD/$H_EMPTY"
cp "$AD/unsat-then-error" "$SD/$H_ERROR"
cp "$AD/json" "$SD/README"
expect "scrub: scrubbed 3 of 4 hex-named entries" 0 "scrubbed 3 of 4" -- prove_cache_scrub "$SD"
expect "scrub: the admitted entry is kept" 0 "" -- test -f "$SD/$H_KEEP"
expect "scrub: the refused entries are deleted" 0 "" -- \
   test ! -e "$SD/$H_JSON" -a ! -e "$SD/$H_EMPTY" -a ! -e "$SD/$H_ERROR"
expect "scrub: a non-hex file is left alone" 0 "" -- test -f "$SD/README"
#  A DIR that is a symlink is refused: nothing behind it is deleted.
SL="$WORK/scrub/p3-fedcba9876543210"
mkdir -p "$WORK/scrub-ext"
cp "$AD/json" "$WORK/scrub-ext/$H_JSON"
ln -s "$WORK/scrub-ext" "$SL"
WANT_ERR="cannot read" expect "scrub: a symlinked directory is refused" 1 "" -- prove_cache_scrub "$SL"
expect "scrub: the entry behind the symlink survives" 0 "" -- test -f "$WORK/scrub-ext/$H_JSON"
#  A DIR that is not named like a generation is refused: nothing is listed or deleted.
mkdir -p "$WORK/scrub/other"
cp "$AD/json" "$WORK/scrub/other/$H_JSON"
WANT_ERR="cannot read" expect "scrub: a directory not named like a generation is refused" 1 "" -- \
   prove_cache_scrub "$WORK/scrub/other"
expect "scrub: its entry survives" 0 "" -- test -f "$WORK/scrub/other/$H_JSON"
#  H1: the generation is a real directory when checked and a symlink to an external directory when
#  entered (the race hook swaps it in between). The scrub must refuse before listing: the refused
#  hex-named entry of the external directory survives, and the scrub fails.
cat >"$WORK/h1-hook" <<'HOOK'
#!/usr/bin/env bash
mv "$H1_GEN" "$H1_GEN.real" && ln -s "$H1_EXT" "$H1_GEN"
HOOK
chmod +x "$WORK/h1-hook"
H1_GEN="$WORK/h1/p3-0123456789abcdef"
H1_EXT="$WORK/h1-ext"
mkdir -p "$H1_GEN" "$H1_EXT"
cp "$AD/json" "$H1_EXT/$H_JSON"
cp "$AD/json" "$H1_GEN/$H_JSON"
export H1_GEN H1_EXT
PROVE_SCRUB_RACE_HOOK="$WORK/h1-hook" WANT_ERR="cannot read" \
   expect "H1: a generation swapped for an outside link is refused" 1 "" -- prove_cache_scrub "$H1_GEN"
expect "H1: the entry of the outside directory survives" 0 "" -- test -f "$H1_EXT/$H_JSON"

# ---------------------------------------------------------------------------
#  VC cache scrub around gnatprove (prove.sh vc_guard_enter / vc_guard_leave). The fake prover of
#  the GT toolchain counts its runs: an admitted answer is replayed (one prover run in two runs),
#  a refused one is scrubbed before and after, so each run proves again (two runs). The generation
#  is the one of the fixture toolchain; the key is the stub's MC_KEY.
# ---------------------------------------------------------------------------
PL="$WORK/pl"
mkdir -p "$PL"
printf 'unsat\n(:max-memory   17.27\n :total-time   0.01)\n' >"$PL/admitted"
printf 'z3: error while loading shared libraries: libstdc++.so.6: failed to map segment\n' >"$PL/crash"
printf 'unknown\n(:added-eqs 46333\n :total-time 0.01)\n' >"$PL/unknown"
printf '{"results":[],"timings":{}}\n' >"$PL/json"
printf 'unsat\n(error "cannot get model")\nDefaultModel::ee::termsCount = 2\n' >"$PL/cvc5-error"
printf 'unsat\n(:added-eqs 46333\n :arith-conflicts 65\n' >"$PL/truncated"
MC_GEN="$(gen_of "$GT/fake")"
#  One prove.sh run of common on the fake prover: cache root ROOT, the fake answer PAYLOAD, then
#  prove.sh's arguments. Its output is kept in $WORK/mc.out; the status is the run's.
# shellcheck disable=SC2030,SC2031  # the variables are exported for this run only
mc_run() { # ROOT PAYLOAD [PROVE_ARGS...]
   local root="$1" payload="$2"
   shift 2
   (
      export GT_CACHE="$root" STUB_COUNTER="$WORK/counter" STUB_PAYLOAD="$payload"
      gen_run "$@"
   ) >"$WORK/mc.out" 2>&1
}
#  Two runs of common under ROOT with PAYLOAD: prints the prover-run count after each run.
# shellcheck disable=SC2329  # invoked through expect
mc_counts() { # ROOT PAYLOAD [PROVE_ARGS...]
   local root="$1" payload="$2" first second
   shift 2
   rm -f "$WORK/counter"
   mc_run "$root" "$payload" "$@" || return 1
   first="$(cat "$WORK/counter" 2>/dev/null || echo 0)"
   mc_run "$root" "$payload" "$@" || return 1
   second="$(cat "$WORK/counter" 2>/dev/null || echo 0)"
   echo "$first $second"
}
expect "vc: an admitted answer is replayed: one prover run in two" 0 "1 1" -- \
   mc_counts "$WORK/mc-admitted" "$PL/admitted"
for refused in crash unknown json cvc5-error truncated; do
   expect "vc: a refused answer ($refused) is proved again: two prover runs" 0 "1 2" -- \
      mc_counts "$WORK/mc-$refused" "$PL/$refused"
done
ensure "vc: the post-scrub names what it removed" grep -qF 'common: post-scrub removed 1 of 1' "$WORK/mc.out"
#  J2: every accepted form goes through the same two-run path as Z: stored by the first run, kept
#  by both scrubs, replayed by the second (one prover run). For each form, an altered copy and a
#  non-answer after lines the form accepts are refused: proved again (two prover runs).
printf 'unsat\n(:a 1)\nunknown\n' >"$PL/z-then-unknown"
printf 'unsat\n%s\nglobal::totalTime = 1ms\nunknown\n' "$CVC_ERR" >"$PL/c1-then-unknown"
for spec in z3_unsat_stats:z3-blank-tail z3_warn_unsat_stats:w-one-warning cvc5_unsat_stats:c1-ok \
   alt_ergo_valid:c3-ok alt_ergo_valid:c3-blank-between; do
   expect "vc J2: the fixture ${spec#*:} is the form ${spec%%:*}" 0 "${spec%%:*}" -- \
      prove_cache_form "$AD/${spec#*:}"
   expect "vc J2: an admitted ${spec%%:*} answer (${spec#*:}) is replayed: one prover run in two" 0 "1 1" -- \
      mc_counts "$WORK/mc-j2-${spec#*:}" "$AD/${spec#*:}"
done
for refused in "$AD/z3-tail-text" "$PL/z-then-unknown" "$AD/w-other-text" "$AD/w-bad-pos" \
   "$AD/w-then-unknown" "$AD/c1-other-error" "$AD/c1-stray-line" "$PL/c1-then-unknown" \
   "$AD/c3-no-goal" "$AD/c3-invalid" "$AD/c3-then-unknown"; do
   expect "vc J2: a refused answer (${refused##*/}) is proved again: two prover runs" 0 "1 2" -- \
      mc_counts "$WORK/mc-j2-${refused##*/}" "$refused"
done
#  A legacy refused entry planted before the first run is removed by the pre-scrub: the run proves
#  (one prover run), and the admitted answer it then stores is replayed.
LEG="$WORK/mc-legacy"
mkdir -p "$LEG/unknown/common/vc/$MC_GEN"
cp "$PL/crash" "$LEG/unknown/common/vc/$MC_GEN/$MC_KEY"
expect "vc: a legacy refused entry is removed before the first run" 0 "1 1" -- \
   mc_counts "$LEG" "$PL/admitted"
#  The VC lock sits next to the generation directory, never inside it under a hex name.
ensure "vc: the lock file sits next to the generation directory" \
   test -f "$LEG/unknown/common/vc/.lock"
#  Dependencies: cli depends on common. Both invocations are scrubbed: the dependency's legacy
#  refused entry goes before its run, and no refused answer of either remains after the run.
mkdir -p "$GT/libs/cli/config"
: >"$GT/libs/cli/config/aclida_cli_config.gpr"
printf 'with "aclida_common.gpr";\n' >"$GT/libs/cli/aclida_cli.gpr"
rm -rf "$GT/libs/common/obj"
DEP="$WORK/mc-dep"
mkdir -p "$DEP/unknown/common/vc/$MC_GEN"
cp "$PL/crash" "$DEP/unknown/common/vc/$MC_GEN/$MC_KEY"
rm -f "$WORK/counter"
# shellcheck disable=SC2030,SC2031  # the variables are exported for this run only
(
   export GT_CACHE="$DEP" STUB_COUNTER="$WORK/counter" STUB_PAYLOAD="$PL/crash"
   PATH="$GT/bin:$PATH" PROOF_CACHE=on PROOF_CACHE_DIR="$DEP" FAKE_TOOLS="$GT/fake" \
      bash "$GT/tools/prove.sh" cli
) >"$WORK/mc.out" 2>&1
DEP_RC=$?
ensure "vc deps: the crate and its dependency both prove (status 0)" test "$DEP_RC" -eq 0
ensure "vc deps: two prover runs (dependency, then crate), none replayed" \
   test "$(cat "$WORK/counter" 2>/dev/null)" = 2
ensure "vc deps: the dependency's legacy entry is removed by its pre-scrub" \
   grep -qF 'common: pre-scrub removed 1 of 1' "$WORK/mc.out"
ensure "vc deps: no refused answer remains in either cache" \
   test ! -e "$DEP/unknown/common/vc/$MC_GEN/$MC_KEY" -a ! -e "$DEP/unknown/cli/vc/$MC_GEN/$MC_KEY"
#  Another --memlimit is another generation: its own run, its own admitted entry, the default kept.
MLROOT="$WORK/mc-mem"
expect "vc: the default limit proves once in two runs" 0 "1 1" -- mc_counts "$MLROOT" "$PL/admitted"
expect "vc: --memlimit=30 is another generation: it proves once in two runs" 0 "1 1" -- \
   mc_counts "$MLROOT" "$PL/admitted" -- --memlimit=30
ensure "vc: each generation keeps its admitted entry" \
   test -f "$MLROOT/unknown/common/vc/$MC_GEN/$MC_KEY" \
   -a -f "$MLROOT/unknown/common/vc/$(gen_of "$GT/fake" 30)/$MC_KEY"
#  -- --clean keeps an admitted entry: no prover run, the entry is still there.
rm -f "$WORK/counter"
mc_run "$MLROOT" "$PL/crash" -- --clean
ensure "vc: -- --clean keeps an admitted entry and runs no prover" \
   test ! -e "$WORK/counter" -a -f "$MLROOT/unknown/common/vc/$MC_GEN/$MC_KEY"
#  A pre-scrub that cannot read the generation directory: the run goes on without the cache, and
#  says so. The directory is restored at once so that the temporary tree can be removed.
FAILROOT="$WORK/mc-fail"
FAILGEN="$FAILROOT/unknown/common/vc/$MC_GEN"
mkdir -p "$FAILGEN"
cp "$PL/admitted" "$FAILGEN/$MC_KEY"
chmod 000 "$FAILGEN"
WANT_ERR="VC cache scrub failed for common; running without the VC cache" GT_CACHE="$FAILROOT" \
   expect "vc: an unreadable generation makes the pre-scrub fail: the run is uncached" 0 \
   "ok    common" -- gen_out
chmod 755 "$FAILGEN"
#  A user-supplied --memcached-server is the user's: no scrub is run and nothing of it is removed.
OWN="$WORK/mc-own"
mkdir -p "$OWN/unknown/common/vc/$MC_GEN" "$WORK/own-cache"
cp "$PL/crash" "$OWN/unknown/common/vc/$MC_GEN/$MC_KEY"
mc_run "$OWN" "$PL/admitted" -- "--memcached-server=file:$WORK/own-cache"
ensure "vc: a user-supplied --memcached-server is not scrubbed" \
   test -f "$OWN/unknown/common/vc/$MC_GEN/$MC_KEY" -a -z "$(grep -F 'scrub' "$WORK/mc.out")"
#  F4: a user-supplied --memcached-server (after `--`) also governs the dependency run of cli: the
#  dependency gets no managed server and no scrub, and its one --memcached-server is the user's.
F4_OWN="$WORK/f4-own-cache"
mkdir -p "$F4_OWN" "$WORK/mc-f4"
rm -rf "$GT/libs/common/obj"
rm -f "$WORK/args.log"
# shellcheck disable=SC2030,SC2031  # the variables are exported for this run only
(
   export STUB_ARGS_LOG="$WORK/args.log" STUB_WRITE="$GT/libs/common/obj"
   PATH="$GT/bin:$PATH" PROOF_CACHE=on PROOF_CACHE_DIR="$WORK/mc-f4" FAKE_TOOLS="$GT/fake" \
      bash "$GT/tools/prove.sh" cli -- "--memcached-server=file:$F4_OWN"
) >"$WORK/f4.out" 2>&1
F4_DEP="$(grep -F -- '-P aclida_common.gpr' "$WORK/args.log")"
ensure "F4: the dependency run of common is logged" test -n "$F4_DEP"
ensure "F4: the dependency run has exactly one --memcached-server, the user's" \
   test "$(printf '%s\n' "$F4_DEP" | grep -o -- '--memcached-server[^ ]*')" = "--memcached-server=file:$F4_OWN"
ensure "F4: the dependency run is not scrubbed" test -z "$(grep -F 'common: pre-scrub' "$WORK/f4.out")"
#  F3: a VC lock that cannot be taken (flock -x fails) is not ignored: the run goes on without the VC
#  cache, says so, and gnatprove gets no --memcached-server.
mkdir -p "$WORK/flock-fail"
printf '#!/usr/bin/env bash\nexit 1\n' >"$WORK/flock-fail/flock"
chmod +x "$WORK/flock-fail/flock"
rm -f "$WORK/args.log"
# shellcheck disable=SC2030,SC2031  # the variables are exported for this run only
(
   export STUB_ARGS_LOG="$WORK/args.log" STUB_WRITE="$GT/libs/common/obj"
   PATH="$WORK/flock-fail:$GT/bin:$PATH" PROOF_CACHE=on PROOF_CACHE_DIR="$WORK/mc-f3" \
      FAKE_TOOLS="$GT/fake" bash "$GT/tools/prove.sh" common
) >"$WORK/f3.out" 2>&1
F3_RC=$?
ensure "F3: the run with an unlockable VC cache still proves (status 0)" test "$F3_RC" -eq 0
ensure "F3: the run says it goes on without the VC cache" \
   grep -qF 'prove.sh: cannot lock the VC cache of common; running without the VC cache' "$WORK/f3.out"
ensure "F3: gnatprove ran, with no --memcached-server" \
   test -s "$WORK/args.log" -a -z "$(grep -F -- '--memcached-server' "$WORK/args.log")"
#  F2: refresh takes the VC lock of the crate, as a proof run does: while another holder keeps
#  <crate>/vc/.lock, the current generation is not emptied; it is emptied once the lock is released.
F2_CACHE="$GT/f2-cache"
F2_VC="$F2_CACHE/unknown/common/vc"
# shellcheck disable=SC2119  # gen_out is called without arguments here, as in the cases above
GT_PC=on GT_CACHE="$F2_CACHE" gen_out >/dev/null
F2_CUR="$F2_VC/$GEN"
echo s >"$F2_CUR/sentinel"
if [ "$HAVE_FLOCK" -eq 1 ]; then
   F2_HELD="$WORK/f2-held"
   rm -f "$F2_HELD"
   flock -x "$F2_VC/.lock" -c "touch '$F2_HELD'; sleep 1" &
   F2_HOLDER=$!
   for _ in $(seq 1 40); do
      [ -e "$F2_HELD" ] && break
      sleep 0.05
   done
   # shellcheck disable=SC2119  # gen_out is called without arguments here, as in the cases above
   GT_PC=refresh GT_CACHE="$F2_CACHE" gen_out >"$WORK/f2.out" 2>&1 &
   F2_REFRESH=$!
   sleep 0.3
   ensure "F2: while the lock is held, refresh does not empty the generation" test -f "$F2_CUR/sentinel"
   wait "$F2_HOLDER"
   wait "$F2_REFRESH"
   F2_RC=$?
   ensure "F2: once released, refresh empties the generation and succeeds" \
      test ! -e "$F2_CUR/sentinel" -a "$F2_RC" -eq 0
fi
#  Without a working flock, refresh does not delete unlocked: it refuses (exit 1), proves nothing.
echo s >"$F2_CUR/sentinel"
WANT_ERR="cannot lock the VC cache of common; refresh refused" PATH="$WORK/flock-fail:$PATH" GT_PC=refresh \
   GT_CACHE="$F2_CACHE" expect "F2: refresh with no usable flock is refused (exit 1)" 1 "" -- gen_out
ensure "F2: that refused refresh keeps the generation" test -f "$F2_CUR/sentinel"
#  F1: refresh deletes nothing reached through a symlink. A cache root inside the repository that
#  links outside it is refused (exit 2), and so is a generation that is itself a symlink; the
#  external generation survives both.
F1_EXT="$WORK/f1-external"
mkdir -p "$F1_EXT/unknown/common/vc/$GEN"
echo s >"$F1_EXT/unknown/common/vc/$GEN/sentinel"
ln -s "$F1_EXT" "$GT/f1-link"
WANT_ERR="refuses PROOF_CACHE_DIR outside the repository or through a symlink" GT_PC=refresh \
   GT_CACHE="$GT/f1-link" expect "F1: a cache root linking outside the repository is refused (exit 2)" 2 "" -- gen_out
ensure "F1: the external generation survives the refused root" \
   test -f "$F1_EXT/unknown/common/vc/$GEN/sentinel"
F1_ROOT="$GT/f1-gen-root"
mkdir -p "$F1_ROOT/unknown/common/vc"
ln -s "$F1_EXT/unknown/common/vc/$GEN" "$F1_ROOT/unknown/common/vc/$GEN"
WANT_ERR="refuses a symlink in the cache path" GT_PC=refresh GT_CACHE="$F1_ROOT" \
   expect "F1: a generation that is a symlink is refused (exit 2)" 2 "" -- gen_out
ensure "F1: the generation behind the symlink survives" \
   test -f "$F1_EXT/unknown/common/vc/$GEN/sentinel"
#  G2: the path is checked before the lock and used after it. A component swapped for a symlink in
#  that window (the race hook, run right after the lock is taken) must not redirect the removal: the
#  deletion pins the physical directory, so refresh refuses (exit 1) and deletes nothing, whether
#  the link leaves the repository or only points to another place inside it.
cat >"$WORK/g2-hook" <<'HOOK'
#!/usr/bin/env bash
mv "$G2_VC" "$G2_VC.real" && ln -s "$G2_TARGET" "$G2_VC"
HOOK
chmod +x "$WORK/g2-hook"
# shellcheck disable=SC2329  # invoked through expect
g2_refresh() { # TARGET: swap vc/ for a link to TARGET (which holds a generation) during the refresh
   local cache="$GT/g2-cache"
   rm -rf "$cache" "$1"
   mkdir -p "$cache/unknown/common/vc/$GEN" "$1/$GEN"
   echo s >"$cache/unknown/common/vc/$GEN/sentinel"
   echo s >"$1/$GEN/sentinel"
   PROVE_REFRESH_RACE_HOOK="$WORK/g2-hook" G2_VC="$cache/unknown/common/vc" G2_TARGET="$1" \
      GT_PC=refresh GT_CACHE="$cache" gen_out
}
WANT_ERR="cannot refresh" expect "G2: a component swapped for an outside link is refused (exit 1)" 1 "" -- \
   g2_refresh "$WORK/g2-ext"
ensure "G2: the outside generation survives" test -f "$WORK/g2-ext/$GEN/sentinel"
WANT_ERR="cannot refresh" expect "G2: a component swapped for an inside link is refused (exit 1)" 1 "" -- \
   g2_refresh "$GT/g2-inner"
ensure "G2: the inside generation survives" test -f "$GT/g2-inner/$GEN/sentinel"
ensure "G2: no .refresh* directory is left in the targets" \
   test -z "$(find "$WORK/g2-ext" "$GT/g2-inner" -name '.refresh*' 2>/dev/null)"
#  The same swap BEFORE the lock is taken: the lock file is opened from the pinned physical vc/,
#  so refresh refuses (exit 1) and creates no lock file behind the link.
G2_LOCK_CACHE="$GT/g2-lock-cache"
mkdir -p "$G2_LOCK_CACHE/unknown/common/vc/$GEN" "$WORK/g2-lock-ext"
echo s >"$G2_LOCK_CACHE/unknown/common/vc/$GEN/sentinel"
WANT_ERR="cannot lock the VC cache of common; refresh refused" PROVE_REFRESH_LOCK_HOOK="$WORK/g2-hook" \
   G2_VC="$G2_LOCK_CACHE/unknown/common/vc" G2_TARGET="$WORK/g2-lock-ext" GT_PC=refresh \
   GT_CACHE="$G2_LOCK_CACHE" expect "G2: a vc/ swapped for a link before the lock is refused (exit 1)" 1 "" -- gen_out
ensure "G2: no lock file is created behind that link" test -z "$(find "$WORK/g2-lock-ext" -mindepth 1)"
ensure "G2: the generation behind the swap survives" \
   test -f "$G2_LOCK_CACHE/unknown/common/vc.real/$GEN/sentinel"
#  H3: refresh deletes only a staging directory it created. A computed staging name
#  (.refresh-<epoch>-<pid>) may already exist: mv then puts the generation inside it and rm -rf
#  deletes what it held. A stub mv squats every destination of that form (a directory with content,
#  as a leftover or another tool would leave) before the real mv runs; each squat is logged. The
#  generation goes; the squats, an old-form neighbour and a random-looking .refresh.XXXXXX stay.
H3_STUB="$WORK/h3-stub"
H3_FAIL="$WORK/h3-mktemp-fail"
H3_LOG="$WORK/h3-squats"
mkdir -p "$H3_STUB" "$H3_FAIL"
H3_MV="$(command -v mv)"
H3_MKTEMP="$(command -v mktemp)"
cat >"$H3_STUB/mv" <<STUB
#!/usr/bin/env bash
dest="\${*: -1}"
if [[ "\${dest##*/}" =~ ^\\.refresh-[0-9]+-[0-9]+\$ ]]; then
   mkdir -p "\$dest" && echo keep >"\$dest/sentinel" && (cd "\$dest" && pwd -P) >>"$H3_LOG"
fi
exec $H3_MV "\$@"
STUB
cat >"$H3_FAIL/mktemp" <<STUB
#!/usr/bin/env bash
case "\$*" in *.refresh.*) exit 1 ;; esac
exec $H3_MKTEMP "\$@"
STUB
chmod +x "$H3_STUB/mv" "$H3_FAIL/mktemp"
H3_VC="$GT/h3-cache/unknown/common/vc"
# shellcheck disable=SC2329  # invoked through expect
h3_refresh() { # STUBDIR: a fresh generation with neighbours, then refresh with STUBDIR first on PATH
   rm -rf "$GT/h3-cache" "$H3_LOG"
   : >"$H3_LOG"
   mkdir -p "$H3_VC/$GEN" "$H3_VC/.refresh-1700000000-4242" "$H3_VC/.refresh.AbC123"
   echo s >"$H3_VC/$GEN/sentinel"
   echo keep >"$H3_VC/.refresh-1700000000-4242/sentinel"
   echo keep >"$H3_VC/.refresh.AbC123/sentinel"
   PATH="$1:$PATH" GT_PC=refresh GT_CACHE="$GT/h3-cache" gen_out
}
# shellcheck disable=SC2329  # invoked through ensure
h3_squats_kept() {
   local dir
   while IFS= read -r dir; do test -f "$dir/sentinel" || return 1; done <"$H3_LOG"
}
expect "H3: refresh with a squatted old-form staging name succeeds" 0 "ok    common" -- h3_refresh "$H3_STUB"
ensure "H3: the generation is emptied" test ! -e "$H3_VC/$GEN/sentinel"
ensure "H3: a directory at the old computed staging name keeps its content" h3_squats_kept
ensure "H3: an old-form .refresh-<epoch>-<pid> neighbour keeps its content" \
   test -f "$H3_VC/.refresh-1700000000-4242/sentinel"
ensure "H3: a random-looking .refresh.XXXXXX neighbour keeps its content" test -f "$H3_VC/.refresh.AbC123/sentinel"
ensure "H3: no staging directory is left behind" \
   test "$(find "$H3_VC" -maxdepth 1 -name '.refresh.*' | wc -l | tr -d ' ')" = 1
WANT_ERR="cannot refresh" expect "H3: a failed mktemp refuses the refresh (exit 1)" 1 "" -- h3_refresh "$H3_FAIL"
ensure "H3: after a failed mktemp the generation is intact" test -f "$H3_VC/$GEN/sentinel"
ensure "H3: after a failed mktemp the neighbours are intact" \
   test -f "$H3_VC/.refresh-1700000000-4242/sentinel" -a -f "$H3_VC/.refresh.AbC123/sentinel"
#  J1: the refresh root is checked PHYSICALLY, whether it exists or not. A lexical prefix of the
#  repository is not enough: `..` that leaves it, a symlink inside it, an absent parent, are all
#  refused before anything is created or deleted. A legitimate absent root under it is accepted.
J1_ERR="refuses PROOF_CACHE_DIR outside the repository or through a symlink"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/../j1-absent" \
   expect "J1: refresh with \$REPO/../external, absent, is refused (exit 2)" 2 "" -- gen_out
ensure "J1: that external root is not created" test ! -e "$WORK/j1-absent"
mkdir -p "$WORK/j1-present"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/../j1-present" \
   expect "J1: refresh with \$REPO/../external, present, is refused (exit 2)" 2 "" -- gen_out
ensure "J1: nothing is created in that external root" test -z "$(ls -A "$WORK/j1-present")"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/j1-a/../../j1-dotdot" \
   expect "J1: refresh with \$REPO/a/../../external, a absent, is refused (exit 2)" 2 "" -- gen_out
mkdir -p "$GT/j1-b"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/j1-b/../../j1-dotdot" \
   expect "J1: refresh with \$REPO/b/../../external, b present, is refused (exit 2)" 2 "" -- gen_out
ensure "J1: neither external root is created" test ! -e "$WORK/j1-dotdot" -a ! -e "$GT/j1-a"
mkdir -p "$WORK/j1-link-target"
ln -s "$WORK/j1-link-target" "$GT/j1-link"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/j1-link/cache" \
   expect "J1: refresh through a symlink inside the repository that leads out is refused (exit 2)" 2 "" -- gen_out
ln -s "$GT/j1-b" "$GT/j1-inner-link"
WANT_ERR="$J1_ERR" GT_PC=refresh GT_CACHE="$GT/j1-inner-link/cache" \
   expect "J1: refresh through a symlink inside the repository that stays in is refused (exit 2)" 2 "" -- gen_out
ensure "J1: nothing is created behind either link" \
   test -z "$(find "$WORK/j1-link-target" "$GT/j1-b" -mindepth 1)"
GT_PC=refresh GT_CACHE="$GT/j1-new/cache" \
   expect "J1: refresh with an absent root under the repository is accepted" 0 "ok    common" -- gen_out
ensure "J1: that run writes its generation under the accepted root" \
   test -d "$GT/j1-new/cache/unknown/common/vc/$GEN"
#  The check itself (prove_physical_under ROOT PATH).
expect "J1: physical_under: an absent path below the root is its physical form" 0 "$GT/j1-x/y" -- \
   prove_physical_under "$GT" "$GT/j1-x/y/"
expect "J1: physical_under: \`.\` and \`..\` inside the existing part are resolved" 0 "$GT/j1-x" -- \
   prove_physical_under "$GT" "$GT/./j1-b/../j1-x"
ln -s "$GT" "$WORK/j1-above"
expect "J1: physical_under: a symlink above the root is resolved" 0 "$GT/j1-x" -- \
   prove_physical_under "$GT" "$WORK/j1-above/j1-x"
expect "J1: physical_under: a relative path is refused" 1 "" -- prove_physical_under "$GT" "gt/j1-x"
expect "J1: physical_under: the root itself is refused" 1 "" -- prove_physical_under "$GT" "$GT/j1-b/.."
expect "J1: physical_under: \`.\` in the absent part is refused" 1 "" -- \
   prove_physical_under "$GT" "$GT/j1-x/./y"
expect "J1: physical_under: \`..\` in the absent part is refused" 1 "" -- \
   prove_physical_under "$GT" "$GT/j1-x/../j1-b"
expect "J1: physical_under: an empty component in the absent part is refused" 1 "" -- \
   prove_physical_under "$GT" "$GT/j1-x//y"
ln -s "$WORK/j1-nowhere" "$GT/j1-dangling"
expect "J1: physical_under: a dangling symlink inside the root is refused" 1 "" -- \
   prove_physical_under "$GT" "$GT/j1-dangling/x"
expect "J1: physical_under: a path holding a newline is refused" 1 "" -- \
   prove_physical_under "$GT" "$GT/j1-x"$'\n'"y"

# ---------------------------------------------------------------------------
#  tools/ci/check_prove_flow.sh: the CI gate compares the normalised capture with the NORMALISED
#  baseline (prove_baseline_findings), as tools/prove_diff.sh does. A committed baseline may carry
#  the status decoration of older runs; a naked capture of the same findings is not a NEW.
# ---------------------------------------------------------------------------
CPF_ROOT="$WORK/cpf"
mkdir -p "$CPF_ROOT/tools/ci"
cp "$REPO_ROOT/tools/ci/check_prove_flow.sh" "$CPF_ROOT/tools/ci/"
cp "$REPO_ROOT/tools/prove_findings.sh" "$CPF_ROOT/tools/"

#  cpf_expect NAME WANT_RC WANT_TEXT RAW BASELINE: exit status WANT_RC, output (both streams) has WANT_TEXT.
cpf_expect() {
   local name="$1" want_rc="$2" want_text="$3" out rc
   case_no=$((case_no + 1))
   out="$(bash "$CPF_ROOT/tools/ci/check_prove_flow.sh" "$4" "$5" cli 2>&1)"
   rc=$?
   if [ "$rc" -eq "$want_rc" ] && grep -qF -- "$want_text" <<<"$out"; then
      echo "ok   $case_no $name"
   else
      echo "FAIL $case_no $name: rc=$rc (want $want_rc), want text '$want_text'"
      sed 's/^/     /' <<<"$out"
      failures=$((failures + 1))
   fi
}

#  The capture is naked (no decoration); the baseline is the decorated form a past run committed.
cat >"$WORK/cpf-1.raw" <<'EOF'
libs/cli/src/aclida-x.adb:12:3: medium: assertion might fail (e.g. when X = 1) [provers gave up]
libs/cli/src/aclida-x.adb:40:3: medium: postcondition might fail
libs/cli/src/aclida-x.adb:41:3: high: precondition might fail
Summary logged in /tmp/gnatprove.out
EOF
cat >"$WORK/cpf-1.base" <<'EOF'
#mode=full
#args=-k
cli|aclida-x.adb|check|medium|assertion might fail (e.g. when X = 1) [provers reached step limit]
cli|aclida-x.adb|check|medium|postcondition might fail (step limit reached)
cli|aclida-x.adb|check|high|precondition might fail [provers gave up]
EOF
cpf_expect "CPF: decorated baseline vs naked capture of the same findings: no NEW" 0 \
   "no finding beyond the baseline" "$WORK/cpf-1.raw" "$WORK/cpf-1.base"

#  A real new finding (a check the baseline does not hold) is a NEW, whatever the decoration.
cat >"$WORK/cpf-2.raw" <<'EOF'
libs/cli/src/aclida-x.adb:12:3: medium: assertion might fail [provers gave up]
libs/cli/src/aclida-x.adb:40:3: medium: postcondition might fail
libs/cli/src/aclida-x.adb:41:3: high: precondition might fail
libs/cli/src/aclida-z.adb:3:9: high: loop invariant might fail
Summary logged in /tmp/gnatprove.out
EOF
cpf_expect "CPF: a real new finding against a decorated baseline: NEW" 1 \
   "FAIL — 1 new finding(s)" "$WORK/cpf-2.raw" "$WORK/cpf-1.base"

if [ "$failures" -eq 0 ]; then
   echo "test-prove-tools: $case_no case(s) passed"
   exit 0
fi
echo "test-prove-tools: $failures of $case_no case(s) FAILED" >&2
exit 1
