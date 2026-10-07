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
# ADR-0019 exceptions (decided by the project owner):
#   (a) Float_IO image formatting: a file whose ONLY non-comment
#       Ada.Text_IO reference is `Ada.Text_IO.Float_IO` may `with
#       Ada.Text_IO;`. The current instances are
#       libs/cli/src/aclida-cli-types-constrained-floats.adb and
#       libs/cli/src/aclida-cli-types-constrained-fixed_point.adb.
#   (b) docgen tool file I/O: libs/docgen/src/aclida_docgen-writer.adb
#       is the tool's single file-I/O module and is allowlisted whole.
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

# ADR-0019 exception: docgen tool file I/O
whole_file_allowlist=(
   "libs/docgen/src/aclida_docgen-writer.adb"
)

# ADR-0019 exception: Float_IO image formatting only.
float_io_allowlist=(
   "libs/cli/src/aclida-cli-types-constrained-floats.adb"
   "libs/cli/src/aclida-cli-types-constrained-fixed_point.adb"
)

is_in_allowlist() {
   local needle="$1"
   shift
   local item
   for item in "$@"; do
      [[ "$item" == "$needle" ]] && return 0
   done
   return 1
}

mapfile -t files < <(
   find "${roots[@]}" -type f \( -name '*.ads' -o -name '*.adb' \) \
      ! -path '*/alire/cache/*' \
      ! -path '*/obj/*' \
      ! -path '*/lib/*' \
      ! -path '*/config/*' \
      ! -path '*/tests/*' 2>/dev/null | sort
)

violations=()

for file in "${files[@]}"; do
   if is_in_allowlist "$file" "${whole_file_allowlist[@]}"; then
      continue
   fi

   while IFS= read -r hit; do
      content="${hit#*:*:}"
      trimmed="${content#"${content%%[![:space:]]*}"}"
      # Ignore comment-only lines (documentation may name the banned unit).
      if [[ "$trimmed" == --* ]]; then
         continue
      fi

      if is_in_allowlist "$file" "${float_io_allowlist[@]}"; then
         # Float_IO image construction, or the `with Ada.Text_IO;` that
         # brings it in, are the only permitted references. Any other
         # reference in the file falls through to the violation list.
         if [[ "$content" =~ Ada\.Text_IO\.Float_IO ]]; then
            continue
         fi
         if [[ "$trimmed" =~ ^with[[:space:]]+Ada\.Text_IO[[:space:]]*\;?[[:space:]]*$ ]]; then
            continue
         fi
      fi

      violations+=("$hit")
   done < <(grep -HnE -e 'with[[:space:]]+Ada\.Text_IO' -e 'Ada\.Text_IO\.' "$file" 2>/dev/null || true)
done

if (( ${#violations[@]} > 0 )); then
   printf 'FAIL: Ada.Text_IO references found (ADR-0019 forbids them).\n' >&2
   printf 'Use Aclida.Terminal.Emit / Emit_Line / New_Line instead.\n\n' >&2
   for line in "${violations[@]}"; do
      printf '   %s\n' "$line"
   done
   exit 1
fi

printf 'OK: no Ada.Text_IO references in:\n'
for r in "${roots[@]}"; do printf '   %s\n' "$r"; done
exit 0
