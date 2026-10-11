#!/usr/bin/env bash
# Compile-time probe of the "no built-in regex operation" rule (A27,
# FUNC-CS-006 / llr_10_constrained_strings.6).
#
# Two negative probes must FAIL to compile: an application calling `Matches`
# or `Matches_Regex` on the string `Constraint_Builder` must be rejected by
# the compiler, and the rejection must name the missing selector precisely
# (so a failed build for an unrelated reason cannot pass as this rule).
#
# Usage:
#   tests/scripts/check_string_regex.sh                 # all backends
#   tests/scripts/check_string_regex.sh standard vss    # a subset
#
# Exit codes:
#   0  every selected backend rejected both negative probes with the marker
#   1  a negative probe compiled / failed for an unexpected reason
#   2  invalid backend name
#
# The script sets STRING_TYPE (and the wide encoding) for gprbuild only; it
# does not edit any manifest.

set -euo pipefail

ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_string_regex"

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
   if (cd "$CLI_DIR" && STRING_TYPE="$b" alr exec -- gprbuild -P "$PROBE_DIR/string_regex_negative.gpr" \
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

   run_negative "Constraint_Builder has no Matches operation" \
      string_regex_negative_matches.adb 'no selector "Matches" for private type "Constraint_Builder"'
   run_negative "Constraint_Builder has no Matches_Regex operation" \
      string_regex_negative_matches_regex.adb 'no selector "Matches_Regex" for private type "Constraint_Builder"'
done

exit "$overall"
