#!/usr/bin/env bash
# Compile-time probe of the shipped help surface (Track 2 / A23, W2-RL-005).
#
# * The positive probe `with`s only the shipped aclida_cli library, builds a
#   help document through the public Builder/Renderer handle API, renders and
#   frees it, and prints the byte size of the remaining public help types.
# * The two negative probes must FAIL to compile: one names the private
#   Section_Vector, the other `with`s the test-project-only Help.Test_Seam.
#
# Usage:
#   tests/scripts/check_help_surface.sh                 # all backends
#   tests/scripts/check_help_surface.sh standard vss    # a subset
#
# Exit codes:
#   0  every selected backend rendered and both negative probes were rejected
#   1  a positive probe failed, or a negative probe compiled / failed wrongly
#   2  invalid backend name
#
# The script sets STRING_TYPE (and the wide encoding) for gprbuild only; it
# does not edit any manifest.

set -euo pipefail

ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_help_surface"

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
   if (cd "$CLI_DIR" && STRING_TYPE="$b" alr exec -- gprbuild -P "$PROBE_DIR/help_surface_negative.gpr" \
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

   if ! (cd "$CLI_DIR" && STRING_TYPE="$b" alr exec -- gprbuild \
            -P "$PROBE_DIR/help_surface_probe.gpr" -p) 2>&1 | tail -4; then
      printf 'FAIL: backend %s — positive probe did not build\n' "$b"
      overall=1
      continue
   fi

   if ! "$PROBE_DIR/bin/$b/help_surface_probe"; then
      printf 'FAIL: backend %s — positive probe did not render\n' "$b"
      overall=1
      continue
   fi

   run_negative "Section_Vector is not visible to an application" \
      help_surface_negative_section.adb '"Section_Vector" is not a visible entity'
   run_negative "Help.Test_Seam is not shipped in the library" \
      help_surface_negative_seam.adb 'file "aclida-cli-help-test_seam.ads" not found'
done

exit "$overall"
