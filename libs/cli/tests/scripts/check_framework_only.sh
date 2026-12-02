#!/usr/bin/env bash
# Compile-time probe of the framework-only recording state (T3-6c,
# llr_7_exit_codes.19, human decision 2026-11-14).
#
# Four negative probes must FAIL to compile, each with the precise marker, so
# that a failed build for an unrelated reason cannot pass as the rule:
#
#   * Aclida.CLI.Diagnostics.Start_Run  (restart of the recording numbers) is not
#     part of the public diagnostics API;
#   * Aclida.CLI.Diagnostics.Restore_Reported (a saved reported list put back with
#     its old numbers) is not part of it either;
#   * Aclida.CLI.Recording, the private child of Aclida.CLI that holds both, cannot
#     be named by a unit outside Aclida.CLI (a hook, an application, a test);
#   * Aclida.CLI.Translator_Failure, a private child of Aclida.CLI, is not named
#     by a unit outside Aclida.CLI either.
#
# Usage:
#   tests/scripts/check_framework_only.sh
#
# Exit codes:
#   0  every probe was rejected with its marker
#   1  a probe compiled / failed for an unexpected reason
#
# The probes build with the default string representation (standard).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_framework_only"

overall=0

run_negative () {
   local name="$1" source="$2" marker="$3" log
   log="$(mktemp)"
   if (cd "$CLI_DIR" && alr -n exec -- gprbuild -P "$PROBE_DIR/framework_only_negative.gpr" \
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

run_negative "Diagnostics.Start_Run is not public" \
   framework_only_negative_start_run.adb '"Start_Run" not declared in "Diagnostics"'
run_negative "Diagnostics.Restore_Reported is not public" \
   framework_only_negative_restore.adb '"Restore_Reported" not declared in "Diagnostics"'
run_negative "Aclida.CLI.Recording is a private child (framework only)" \
   framework_only_negative_recording.adb 'unit in with clause is private child unit'
run_negative "Aclida.CLI.Translator_Failure is a private child (framework only)" \
   framework_only_negative_translator_failure.adb 'unit in with clause is private child unit'

exit "$overall"
