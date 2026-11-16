#!/usr/bin/env bash
# stack_limit.sh
# Raise the soft stack limit to the size the Aclida runtime needs (KI-037).
#
# Source it, then call one of the two entry points:
#
#   source "$REPO_ROOT/tools/stack_limit.sh"
#   aclida_require_stack          # strict
#   aclida_warn_stack             # tolerant
#
# KI-037: under the `vss` anystrings backend the help builder holds a ~9 MiB
# `Command_Registry` temporary (`Build_Help_Document_With_Capabilities`, see
# `-fstack-usage`), above the 8 MiB main-thread stack macOS gives a process.
# `--help` then dies with `STORAGE_ERROR : stack overflow` instead of printing.
# The by-value registry is gone (ADR-0043 D20a) and the test registries live on
# the heap (D20b): tools/run_e2e.sh and run-all-backends.sh run on the default
# 8 MiB stack and no longer source this file (KI-037, lot L6).
#
# Remaining caller (KI-037):
#   tools/prove.sh (aclida_warn_stack). libs/cli proves under 8 MiB without it.
#
# Entry points:
#   aclida_require_stack   STRICT: returns non-zero when the limit cannot be
#                          raised. No caller since lot L6; a bare STORAGE_ERROR
#                          must still never be the first symptom of a
#                          stack-hungry script.
#   aclida_warn_stack      TOLERANT: prints the same KI-037 message but returns
#                          0, so a caller whose failure is not fatal (the
#                          prover recursion in tools/prove.sh) continues as
#                          before.
#
# Decision (aclida_stack_plan, testable with explicit values):
#   * soft `unlimited`, or numeric and at least the required size: KEEP it,
#     whatever the hard limit is. The helper NEVER lowers an existing soft
#     limit (a finite 100 MiB soft limit under an `unlimited` hard limit stays
#     100 MiB).
#   * otherwise the hard limit decides: numeric and below the required size
#     REFUSES (the message names KI-037, the required size and the hard limit);
#     `unlimited` or at least the required size RAISES the soft limit.
#
# The target is 65520 KiB: the largest `ulimit -s` macOS accepts (Linux may
# allow more or `unlimited`).
#
# Environment:
#   ACLIDA_STACK_KB   override the required soft stack size, in KiB.

ACLIDA_REQUIRED_STACK_KB="${ACLIDA_STACK_KB:-65520}"

aclida_is_number () {
   [[ "$1" =~ ^[0-9]+$ ]]
}

# Pure decision over a soft/hard pair and the required size (KiB). Echoes one
# of `keep`, `raise`, `refuse`; `unlimited` is accepted for either limit.
aclida_stack_plan () {
   local soft="$1" hard="$2" required="$3"
   if [[ "$soft" == "unlimited" ]] || { aclida_is_number "$soft" && (( soft >= required )); }; then
      echo keep
   elif aclida_is_number "$hard" && (( hard < required )); then
      echo refuse
   else
      echo raise
   fi
}

# Core: apply the plan. Prints the KI-037 message and returns non-zero on
# refusal or when the raise does not take effect.
aclida_ensure_stack () {
   local required="$ACLIDA_REQUIRED_STACK_KB"
   local soft hard plan

   soft="$(ulimit -S -s 2>/dev/null)" || {
      printf 'stack: KI-037 — cannot read the soft stack limit (ulimit -S -s)\n' >&2
      return 1
   }
   hard="$(ulimit -H -s 2>/dev/null)" || hard="$soft"

   plan="$(aclida_stack_plan "$soft" "$hard" "$required")"

   if [[ "$plan" == "keep" ]]; then
      return 0
   fi

   if [[ "$plan" == "refuse" ]]; then
      printf 'stack: KI-037 — the vss example binaries need a %s KiB stack, but the hard limit is %s KiB\n' \
         "$required" "$hard" >&2
      printf 'stack: raise the hard limit in the parent shell, or run the binaries on a shell whose hard limit is at least %s KiB\n' \
         "$required" >&2
      return 1
   fi

   if ! ulimit -S -s "$required" 2>/dev/null; then
      printf 'stack: KI-037 — could not raise the soft stack limit to %s KiB (soft %s, hard %s)\n' \
         "$required" "$soft" "$hard" >&2
      return 1
   fi

   # Verify the raise took effect (some shells clamp silently).
   soft="$(ulimit -S -s 2>/dev/null)"
   if [[ "$soft" == "unlimited" ]] || { aclida_is_number "$soft" && (( soft >= required )); }; then
      return 0
   fi
   printf 'stack: KI-037 — the soft stack limit is still %s KiB after asking for %s KiB\n' \
      "$soft" "$required" >&2
   return 1
}

# STRICT entry point: propagate the failure.
aclida_require_stack () {
   aclida_ensure_stack
}

# TOLERANT entry point: the KI-037 message is printed by the core, then the
# caller is told the run continues; always returns 0.
aclida_warn_stack () {
   if ! aclida_ensure_stack; then
      printf 'stack: KI-037 — continuing without a raised stack limit; the run may fail later\n' >&2
   fi
   return 0
}
