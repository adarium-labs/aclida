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
#   tests/scripts/check_execution_context.sh                 # all backends
#   tests/scripts/check_execution_context.sh standard vss    # a subset
#
# Exit codes:
#   0  every selected backend rejected the negative probe with the marker
#   1  the negative probe compiled / failed for an unexpected reason
#   2  invalid backend name
#
# The script sets STRING_TYPE (and the wide encoding) for gprbuild only; it
# does not edit any manifest.

set -euo pipefail

ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_execution_context"

if (( $# > 0 )); then
   selected=("$@")
else
   selected=("${ALL_BACKENDS[@]}")
fi

for b in "${selected[@]}"; do
   match=0
   for known in "${ALL_BACKENDS[@]}"; do
      [[ "$b" == "$known" ]] && { match=1; break; }
   done
   if (( ! match )); then
      printf 'error: unknown backend "%s". Known: %s\n' "$b" "${ALL_BACKENDS[*]}" >&2
      exit 2
   fi
done

overall=0

run_negative () {
   local name="$1" source="$2" marker="$3" log
   log="$(mktemp)"
   if (cd "$CLI_DIR" && STRING_TYPE="$b" alr -n exec -- gprbuild -P "$PROBE_DIR/execution_context_negative.gpr" \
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

for b in "${selected[@]}"; do
   printf '\n=== backend: %s ===\n' "$b"
   case "$b" in
      wide_string|wide_wide_string) export ANYSTRING_WIDE_ENV_ENCODING="${ANYSTRING_WIDE_ENV_ENCODING:-utf_8}" ;;
      *) unset ANYSTRING_WIDE_ENV_ENCODING || true ;;
   esac

   run_negative "Get_Option (Ctx, Name) was removed (Strategy required)" \
      execution_context_negative_get_option.adb 'missing argument for parameter "Strategy" in call to "Get_Option"'
done

exit "$overall"
