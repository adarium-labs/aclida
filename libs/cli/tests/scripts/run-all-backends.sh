#!/usr/bin/env bash
# Run the libs/cli test suite under every anystrings backend.
#
# Usage:
#   tests/scripts/run-all-backends.sh                 # run all backends
#   tests/scripts/run-all-backends.sh standard vss    # run a subset
#   BACKENDS="standard vss" tests/scripts/run-all-backends.sh
#   KEEP_PINS=1 tests/scripts/run-all-backends.sh     # leave the manifests pinned
#
# Exit codes:
#   0  every requested backend built and ran with 0 failed assertions / errors,
#      and its help surface probe (check_help_surface.sh), its string regex
#      absence probe (check_string_regex.sh) and its execution-context
#      narrowing probe (check_execution_context.sh) passed
#   1  build failed or a backend reported failed assertions or unexpected errors
#   2  invalid backend name / invocation
#
# Notes:
# * Each run mutates libs/cli/alire.toml and libs/cli/tests/alire.toml
#   in-place (the STRING_TYPE build switch). The original manifests are
#   restored on exit (via trap), unless KEEP_PINS=1.
# * The Aclida libraries (aclida_cli, aclida_style, aclida_terminal, ...)
#   and the aclida_cli_tests project are partitioned per backend
#   (obj/<backend>[/<encoding>], lib/<backend>[/<encoding>]; the tests add
#   /<profile> and use bin/<backend>[/<encoding>]), so nothing is wiped
#   between backends: each backend's objects are only ever compiled against
#   that backend's anystrings sources (the swap-source-directory mechanism
#   of anystrings is invisible to gprbuild's dependency tracker), and a
#   second run is incremental.

set -euo pipefail

ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
REPO_ROOT="$(cd "$CLI_DIR/../.." && pwd)"

# CI build switches: a build tree restored from the actions/cache entry of
# this backend is reused exactly when its sources are unchanged
# (tools/ci/ci_build_switches.sh).
# shellcheck source=../../../../tools/ci/ci_build_switches.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/ci/ci_build_switches.sh"

CLI_MANIFEST="$CLI_DIR/alire.toml"
TESTS_MANIFEST="$TESTS_DIR/alire.toml"

CLI_BACKUP="$CLI_MANIFEST.t3-backends.bak"
TESTS_BACKUP="$TESTS_MANIFEST.t3-backends.bak"

KEEP_PINS="${KEEP_PINS:-0}"

cleanup () {
   local exit_code=$?
   if [[ "$KEEP_PINS" != "1" ]]; then
      [[ -f "$CLI_BACKUP" ]]   && mv "$CLI_BACKUP"   "$CLI_MANIFEST"   || true
      [[ -f "$TESTS_BACKUP" ]] && mv "$TESTS_BACKUP" "$TESTS_MANIFEST" || true
   else
      rm -f "$CLI_BACKUP" "$TESTS_BACKUP" || true
   fi
   exit "$exit_code"
}
trap cleanup EXIT

selected=()
if (( $# > 0 )); then
   selected=("$@")
elif [[ -n "${BACKENDS:-}" ]]; then
   # shellcheck disable=SC2206
   selected=($BACKENDS)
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

cp "$CLI_MANIFEST"   "$CLI_BACKUP"
cp "$TESTS_MANIFEST" "$TESTS_BACKUP"

add_environment_export () {
   # add_environment_export MANIFEST KEY VALUE
   #
   # Add KEY.set = "VALUE" to the manifest's [environment] table, appending that
   # table when the manifest has none. Hand-rolled instead of `sed -i`: GNU sed
   # wants `sed -i EXPR`, BSD sed wants `sed -i '' EXPR`, and CI (GNU sed) and
   # macOS (BSD sed) both run this script.
   local manifest="$1" key="$2" value="$3"
   local tmp="$manifest.t3-backends.tmp"
   local header
   header="$(awk '/^\[environment\][[:space:]]*$/ { print NR; exit }' "$manifest")"
   if [[ -n "$header" ]]; then
      # Insert right below the header so the key belongs to that table; a key
      # added after another table's header would land in the wrong one.
      awk -v header_line="$header" -v key="$key" -v value="$value" '
         { print }
         NR == header_line { printf "%s.set = \"%s\"\n", key, value }
      ' "$manifest" > "$tmp" || { rm -f "$tmp"; return 1; }
   else
      { cat "$manifest"; printf '\n[environment]\n%s.set = "%s"\n' "$key" "$value"; } > "$tmp" \
         || { rm -f "$tmp"; return 1; }
   fi
   mv "$tmp" "$manifest"
}

pin_cli_manifest () {
   local backend="$1"
   cp "$CLI_BACKUP" "$CLI_MANIFEST"
   #  libs/cli/alire.toml already exports an environment (ADAFLAGS: Ada 2022);
   #  appending a second [environment] table would be invalid TOML.
   add_environment_export "$CLI_MANIFEST" STRING_TYPE "$backend"
}

pin_tests_manifest () {
   local backend="$1"
   cp "$TESTS_BACKUP" "$TESTS_MANIFEST"
   add_environment_export "$TESTS_MANIFEST" STRING_TYPE "$backend"
}

run_backend () {
   local backend="$1"
   printf '\n=== backend: %s ===\n' "$backend"

   pin_cli_manifest "$backend"
   pin_tests_manifest "$backend"

   #  The test build compiles the aclida_cli library as a dependency (into
   #  its per-backend obj/lib), so no separate root build: a root build of
   #  libs/cli regenerates its config with the development profile and
   #  forces the next dependent build to recompile the whole library.
   #  A failed build must stop this backend: run_backend is called under `if`,
   #  where set -e does not reach the subshell, so the status is checked here
   #  (otherwise a stale binary from an earlier build would run).
   (
      cd "$TESTS_DIR"
      alr build -- "${ACLIDA_CI_GPRBUILD_SWITCHES[@]}"
   ) || { printf 'error: backend %s — build failed\n' "$backend" >&2; return 1; }

   local bin_subdir="$backend"
   case "$backend" in
      wide_string|wide_wide_string)
         bin_subdir="$backend/${ANYSTRING_WIDE_ENV_ENCODING:-utf_8}"
         ;;
   esac
   #  ACLIDA_CONVERSION_PROBE=enabled builds the suite into bin/<...>/probe
   #  (aclida_cli_tests.gpr, KI-046 seam).
   if [[ "${ACLIDA_CONVERSION_PROBE:-disabled}" == "enabled" ]]; then
      bin_subdir="$bin_subdir/probe"
   fi
   local binary="$TESTS_DIR/bin/$bin_subdir/aclida_cli_tests"

   if [[ ! -x "$binary" ]]; then
      printf 'error: backend %s — binary not found at %s\n' "$backend" "$binary" >&2
      return 1
   fi

   # The suite asserts plain, colourless help text, so it must see what a
   # developer's shell shows. A GitHub runner exports CI=true, which termicap
   # maps to Basic_16: help then comes out coloured and 74 assertions fail on
   # ANSI escapes. Drop the CI markers instead of forcing NO_COLOR, which would
   # change which Aclida.Terminal branches (and so which lines) the run covers.
   local output
   output="$(cd "$TESTS_DIR" && env -u CI -u GITHUB_ACTIONS -u CONTINUOUS_INTEGRATION "$binary" 2>&1)"
   printf '%s\n' "$output" | tail -6

   local failed errors total
   failed=$(grep -E '^Failed Assertions:' <<<"$output" | awk '{print $NF}')
   errors=$(grep -E '^Unexpected Errors:' <<<"$output" | awk '{print $NF}')
   total=$(grep  -E '^Total Tests Run:'   <<<"$output" | awk '{print $NF}')

   if [[ -z "$failed" || -z "$errors" || -z "$total" ]]; then
      printf 'error: backend %s — could not parse AUnit summary\n' "$backend" >&2
      return 1
   fi

   if (( failed != 0 || errors != 0 )); then
      printf 'error: backend %s — failed=%s errors=%s total=%s\n' \
         "$backend" "$failed" "$errors" "$total" >&2
      return 1
   fi

   printf 'ok: backend %s — %s tests passed\n' "$backend" "$total"

   #  The shipped help surface (Track 2 A23 / A24): an application sees the
   #  public handle API only — the positive probe must build and render, the
   #  two negative probes must be rejected by the compiler.
   if ! "$SCRIPT_DIR/check_help_surface.sh" "$backend"; then
      printf 'error: backend %s — help surface probe failed\n' "$backend" >&2
      return 1
   fi

   #  The "no built-in regex operation" rule (A27 / FUNC-CS-006): an
   #  application calling Matches / Matches_Regex on the string
   #  Constraint_Builder must be rejected by the compiler with the precise
   #  missing-selector marker.
   if ! "$SCRIPT_DIR/check_string_regex.sh" "$backend"; then
      printf 'error: backend %s — string regex absence probe failed\n' "$backend" >&2
      return 1
   fi

   #  The removed name-based execution-context accessor (A40 / FUNC-ECN-004):
   #  an application calling `Get_Option (Ctx, Name)` must be rejected by the
   #  compiler with the precise missing-Strategy marker.
   if ! "$SCRIPT_DIR/check_execution_context.sh" "$backend"; then
      printf 'error: backend %s — execution-context narrowing probe failed\n' "$backend" >&2
      return 1
   fi

   #  The framework-only recording state (T3-6c / llr_7_exit_codes.19): a hook
   #  or an application must not restart the recording numbers, put a saved
   #  reported list back, or name the private package that holds them.
   if ! "$SCRIPT_DIR/check_framework_only.sh" "$backend"; then
      printf 'error: backend %s — framework-only recording probe failed\n' "$backend" >&2
      return 1
   fi
   #  The conversion seam is a private child of Aclida.CLI (KI-046 P2-1): a
   #  unit outside the hierarchy must not be able to name it.
   if ! bash "$SCRIPT_DIR/check_conversion_boundary.sh" "$backend"; then
      printf 'error: backend %s — conversion boundary visibility probe failed\n' "$backend" >&2
      return 1
   fi
   return 0
}

overall_status=0
declare -a results

for backend in "${selected[@]}"; do
   if run_backend "$backend"; then
      results+=("ok  $backend")
   else
      results+=("FAIL $backend")
      overall_status=1
   fi
done

printf '\n=== summary ===\n'
for line in "${results[@]}"; do
   printf '%s\n' "$line"
done

exit "$overall_status"
