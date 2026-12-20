#!/usr/bin/env bash
# demo.sh: real-prover demonstration of the stale VC cache replay (proof-cache-key, T3c).
#
# Usage: workflow/proof-cache-key/demo.sh before|after
#
#   before  main's tools/ (1c93b4c4, exported to <worktree>/.demo-main/) on this worktree's libs/
#   after   this branch's tools/prove.sh
#
# Per mode, on crate common, PROOF_CACHE_DIR=/tmp/pck-demo/<mode> (emptied with trash first):
#   A  prove.sh common -- --clean, then -- --memlimit=30   (degraded run; poisons the cache)
#   B  prove.sh common -- --clean, then no limit switch    (default limits, warm cache)
#   C  prove.sh common -- --clean, then PROOF_CACHE=off    (cold reference)
# Expected: before -> findings(B) differ from findings(C)  (RED reproduced)
#           after  -> findings(B) equal   findings(C)      (GREEN)
# Every proof run: flock /tmp/aclida-heavy.lock, PROOF_JOBS=2, one at a time.
# Logs, captures, findings and the per-mode summary go to /tmp/pck-demo-logs/.
# Exit: 0 when the observed relation matches the mode's expectation, 1 otherwise, 2 on usage error.
# Removing .demo-main/ and /tmp/pck-demo/ is left to the caller (trash), after the logs are kept.

set -euo pipefail
export LC_ALL=C

MAIN_REF=1c93b4c4c827457464a96e37c101f140c71d7e23
CRATE=common
HEAVY_LOCK=/tmp/aclida-heavy.lock
LOG_DIR=/tmp/pck-demo-logs

MODE="${1:-}"
case "$MODE" in
   before | after) ;;
   *)
      echo "usage: $0 before|after" >&2
      exit 2
      ;;
esac

WORKTREE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CACHE="/tmp/pck-demo/$MODE"
if [ "$MODE" = before ]; then
   TOOLS="$WORKTREE/.demo-main"
else
   TOOLS="$WORKTREE"
fi

# before: export main's tools/ beside this worktree's libs/ (libs -> ../libs). The export is kept
# out of `git status` by the common exclude file (shared by the worktrees of this repository).
prepare_before() {
   local exclude
   exclude="$(git -C "$WORKTREE" rev-parse --path-format=absolute --git-path info/exclude)"
   grep -qxF '/.demo-main/' "$exclude" 2>/dev/null || printf '/.demo-main/\n' >>"$exclude"
   if [ -e "$TOOLS" ]; then
      trash "$TOOLS"
   fi
   mkdir -p "$TOOLS"
   git -C "$WORKTREE" archive "$MAIN_REF" tools | tar -x -C "$TOOLS"
   ln -s ../libs "$TOOLS/libs"
}

#  Entries of the crate's VC cache (any generation): files named by a 40 or 64 hex digit SHA.
count_entries() {
   find "$CACHE" -path "*/$CRATE/vc/*" -type f -regextype posix-extended \
      -regex '.*/([0-9a-f]{40}|[0-9a-f]{64})' 2>/dev/null | wc -l | tr -d ' '
}

#  run_step STEP PROOF_CACHE PROVE_ARG...: one proof run under the heavy lock. Keeps the log,
#  the capture the run wrote (if any), its findings and a summary row.
run_step() {
   local step="$1" cache_switch="$2" base start end rc capture analysed total errors checks
   local entries scrub
   shift 2
   base="$LOG_DIR/$MODE-$step"
   start="$(date +%s)"
   set +e
   flock "$HEAVY_LOCK" env PROOF_JOBS=2 PROOF_CACHE="$cache_switch" PROOF_CACHE_DIR="$CACHE" \
      "$TOOLS/tools/prove.sh" "$CRATE" "$@" >"$base.log" 2>&1
   rc=$?
   set -e
   end="$(date +%s)"

   #  Only a capture written by this run counts (`-- --clean` writes none).
   capture="$(find "$CACHE" -path "*/$CRATE/last-run.txt" -newermt "@$((start - 1))" -print -quit)"
   analysed=no
   total=- errors=- checks=-
   if [ -n "$capture" ]; then
      cp "$capture" "$base.capture.txt"
      prove_findings "$base.capture.txt" "$CRATE" >"$base.findings"
      read -r total errors checks <<<"$(prove_findings_counts <"$base.findings")"
      if prove_findings_analysed "$base.capture.txt"; then
         analysed=yes
      fi
   else
      : >"$base.findings"
   fi
   entries="$(count_entries)"
   scrub="$(grep -c 'scrub' "$base.log" || true)"
   printf '%s|%s|%s|%s|%s|%s|%s|%s|%s\n' "$step" "$rc" "$((end - start))" "$total" "$errors" \
      "$checks" "$analysed" "$entries" "$scrub" >>"$LOG_DIR/$MODE.summary"
   echo "== $MODE $step: rc=$rc duration=$((end - start))s findings=$total analysed=$analysed" \
      "cache_entries=$entries scrub_lines=$scrub"
}

#  Verdict on B against C, then the mode's expectation.
verdict() {
   local b="$LOG_DIR/$MODE-B-default" c="$LOG_DIR/$MODE-C-off"
   if ! prove_findings_analysed "$b.capture.txt" || ! prove_findings_analysed "$c.capture.txt"; then
      echo "DEMO $MODE: NOT ANALYSED (B or C did not reach the analysis report)"
      return 1
   fi
   if cmp -s "$b.findings" "$c.findings"; then
      if [ "$MODE" = after ]; then
         echo "DEMO after: GREEN (B findings = C findings)"
         return 0
      fi
      echo "DEMO before: RED not reproduced (B findings = C findings)"
      return 1
   fi
   if [ "$MODE" = before ]; then
      echo "DEMO before: RED reproduced (B findings differ from C)"
      return 0
   fi
   echo "DEMO after: RED (B findings differ from C)"
   return 1
}

main() {
   if [ "$MODE" = before ]; then
      prepare_before
   fi
   if [ -e "$CACHE" ]; then
      trash "$CACHE"
   fi
   mkdir -p "$CACHE" "$LOG_DIR"
   : >"$LOG_DIR/$MODE.summary"
   # shellcheck disable=SC1090,SC1091
   source "$TOOLS/tools/prove_findings.sh"

   run_step A-clean on -- --clean
   run_step A-memlimit30 on -- --memlimit=30
   run_step B-clean on -- --clean
   run_step B-default on
   run_step C-clean on -- --clean
   run_step C-off off
   cat "$LOG_DIR/$MODE.summary"
   verdict
}

main
