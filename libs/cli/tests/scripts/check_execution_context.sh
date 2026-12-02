#!/usr/bin/env bash
# Compile-time probe of the execution-context narrowing (A40,
# FUNC-ECN-004 / llr_6_execution_context_narrow.4).
#
# One negative probe must FAIL to compile: an application calling the removed
# name-based accessor `Get_Option (Ctx, Name)` must be rejected by the
# compiler, and the rejection must name the missing Strategy parameter
# precisely (so a failed build for an unrelated reason cannot pass as this
# rule).
#
# Usage:
#   tests/scripts/check_execution_context.sh
#
# Exit codes:
#   0  the negative probe was rejected with the marker
#   1  the negative probe compiled / failed for an unexpected reason
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_execution_context"

overall=0

run_negative () {
   local name="$1" source="$2" marker="$3" log
   log="$(mktemp)"
   if (cd "$CLI_DIR" && alr -n exec -- gprbuild -P "$PROBE_DIR/execution_context_negative.gpr" \
         -XNEGATIVE_MAIN="$source" -p) >"$log" 2>&1; then
      printf 'FAIL: negative probe %s compiled unexpectedly\n' "$name"
      cat "$log"
      overall=1
   elif ! grep -q "$marker" "$log"; then
      printf 'FAIL: negative probe %s failed for an unexpected reason (wanted: %s)\n' "$name" "$marker"
      cat "$log"
      overall=1
   else
      printf 'ok: %s\n' "$name"
   fi
   rm -f "$log"
}

run_negative "Get_Option (Ctx, Name) was removed (Strategy required)" \
   execution_context_negative_get_option.adb 'missing argument for parameter "Strategy" in call to "Get_Option"'

exit "$overall"
