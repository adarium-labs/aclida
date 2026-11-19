#!/usr/bin/env bash
# Compile-time probe of the conversion seam's visibility (KI-046 P2-1).
#
# Aclida.CLI.Conversion_Boundary is a private child of Aclida.CLI (study
# section 7.1: no extra public unit in the library).  A unit outside Aclida.CLI
# must not be able to name it: the probe must FAIL to compile with the marker
# of a private child (so an unrelated failure cannot pass as the rule).
#
# Usage:
#   tests/scripts/check_conversion_boundary.sh                 # all backends
#   tests/scripts/check_conversion_boundary.sh standard vss    # a subset
#
# Exit codes:
#   0  every selected backend rejected the probe with the private-child marker
#   1  the probe compiled, or failed for another reason
#   2  invalid backend name
#
# The script sets STRING_TYPE (and the wide encoding) for gprbuild only; it
# does not edit any manifest.

set -euo pipefail

ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_conversion_boundary"
MARKER='unit in with clause is private child unit'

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

for b in "${selected[@]}"; do
   printf '\n=== backend: %s ===\n' "$b"
   case "$b" in
      wide_string|wide_wide_string) export ANYSTRING_WIDE_ENV_ENCODING="${ANYSTRING_WIDE_ENV_ENCODING:-utf_8}" ;;
      *) unset ANYSTRING_WIDE_ENV_ENCODING || true ;;
   esac
   log="$(mktemp)"
   if (cd "$CLI_DIR" && STRING_TYPE="$b" alr -n exec -- gprbuild \
         -P "$PROBE_DIR/conversion_boundary_negative.gpr" \
         -XNEGATIVE_MAIN=conversion_boundary_negative_with.adb -p) >"$log" 2>&1; then
      printf 'FAIL: Aclida.CLI.Conversion_Boundary is nameable from outside Aclida.CLI (compiled)\n'
      cat "$log"
      overall=1
   elif ! grep -q "$MARKER" "$log"; then
      printf 'FAIL: Conversion_Boundary probe failed for an unexpected reason (wanted: %s)\n' "$MARKER"
      cat "$log"
      overall=1
   else
      printf 'ok: Aclida.CLI.Conversion_Boundary is a private child (not nameable from outside)\n'
   fi
   rm -f "$log"
done

exit "$overall"
