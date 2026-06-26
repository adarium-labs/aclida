#!/usr/bin/env bash
# T8d (ADR-0019): enforce the workspace-wide ban on Ada.Text_IO.
#
# Aclida.Terminal is the only legitimate I/O boundary across our crate
# bodies. This script scans the project's own source directories
# (libs/*/src) for `with Ada.Text_IO;` or `Ada.Text_IO.*` references
# and fails if any are found. It deliberately skips:
#   * Alire pin caches (libs/*/alire/cache/...) - third-party code
#   * Build outputs (libs/*/obj, libs/*/lib, libs/*/config)
#   * Test directories (libs/*/tests/...) - AUnit fixtures
#     legitimately use Ada.Text_IO to materialise completion-script
#     output on disk
#
# Usage:
#   scripts/check-no-ada-text-io.sh                # default: libs/*/src
#   scripts/check-no-ada-text-io.sh <dir> [...]    # explicit directories
#
# Exit codes:
#   0  clean
#   1  violation found
#   2  invalid invocation

set -euo pipefail

if (( $# > 0 )); then
   roots=("$@")
else
   mapfile -t roots < <(find libs -maxdepth 2 -type d -name src 2>/dev/null | sort)
fi

if (( ${#roots[@]} == 0 )); then
   printf 'error: no scan roots found under libs/*/src\n' >&2
   exit 2
fi

mapfile -t violations < <(
   grep -rnE --include='*.ad?' \
      -e 'with[[:space:]]+Ada\.Text_IO' \
      -e 'Ada\.Text_IO\.' \
      "${roots[@]}" |
   awk -F: '{
      line=$0
      sub(/^[^:]*:[^:]*:/,"",line)
      sub(/^[[:space:]]*/,"",line)
      if (line !~ /^--/) print
   }'
)

if (( ${#violations[@]} > 0 )); then
   printf 'FAIL: Ada.Text_IO references found (ADR-0019 forbids them).\n' >&2
   printf 'Use Aclida.Terminal.Emit / Emit_Line / New_Line instead.\n\n' >&2
   for line in "${violations[@]}"; do
      printf '   %s\n' "$line" >&2
   done
   exit 1
fi

printf 'OK: no Ada.Text_IO references in:\n'
for r in "${roots[@]}"; do printf '   %s\n' "$r"; done
exit 0
