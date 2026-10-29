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
#   2  invalid invocation / scan could not be completed

set -euo pipefail

# --- Bash 3.2-compatible helpers -------------------------------------------
# macOS ships Bash 3.2 and has no `mapfile`. These helpers replace it and make
# enumeration / read failures visible: a scan that cannot see the whole tree
# must fail instead of reporting a truncated-but-clean result.

# Read newline-delimited stdin into the array named by $1.
read_lines_into () {
   local __name="$1"
   eval "$__name=()"
   local __line
   while IFS= read -r __line; do
      eval "$__name+=($(printf '%q' "$__line"))"
   done
   return 0
}

# Collect `find "$@"` output into the array named by $1. Any enumeration error
# (missing root, unreadable directory, I/O failure) aborts the scan.
collect_find_into () {
   local __name="$1"; shift
   local __out __err __status=0
   __out="$(mktemp)"; __err="$(mktemp)"
   find "$@" >"$__out" 2>"$__err" || __status=$?
   if (( __status != 0 )); then
      printf 'error: source enumeration failed (find exit %d):\n' "$__status" >&2
      sed 's/^/   /' "$__err" >&2
      rm -f "$__out" "$__err"
      return 2
   fi
   sort -o "$__out" "$__out"
   read_lines_into "$__name" <"$__out"
   rm -f "$__out" "$__err"
   return 0
}

# Reject a missing / non-directory / unreadable scan root up front.
validate_roots () {
   local __root
   for __root in "$@"; do
      if [[ ! -d "$__root" ]]; then
         printf 'error: scan root is not an existing directory: %s\n' "$__root" >&2
         return 2
      fi
      if [[ ! -r "$__root" ]]; then
         printf 'error: scan root is not readable: %s\n' "$__root" >&2
         return 2
      fi
   done
   return 0
}

if (( $# > 0 )); then
   roots=("$@")
else
   roots=()
   collect_find_into roots libs -maxdepth 2 -type d -name src || exit 2
fi

if (( ${#roots[@]} == 0 )); then
   printf 'error: no scan roots found under libs/*/src\n' >&2
   exit 2
fi

validate_roots "${roots[@]}" || exit 2

# ADR-0019 exception: docgen tool file I/O
whole_file_allowlist=(
   "libs/docgen/src/aclida_docgen-writer.adb"
)

# ADR-0019 exception (output transport, llr_39_nfr.10): the platform writer
# flushes the application's Text_IO buffers before its own raw write, so that
# a handler's buffered line cannot appear after a framework diagnostic. The
# file may only WITH Ada.Text_IO and use Flush / Standard_Output /
# Standard_Error / File_Type -- it never writes framework output through it.
flush_only_allowlist=(
   "libs/aclida_terminal/src/aclida-terminal-platform.adb"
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

files=()
collect_find_into files "${roots[@]}" \
   -type f \( -name '*.ads' -o -name '*.adb' \) \
   ! -path '*/alire/cache/*' \
   ! -path '*/obj/*' \
   ! -path '*/lib/*' \
   ! -path '*/config/*' \
   ! -path '*/tests/*' || exit 2

violations=()
scan_err="$(mktemp)"
trap 'rm -f "$scan_err"' EXIT

if (( ${#files[@]} > 0 )); then
   for file in "${files[@]}"; do
      if is_in_allowlist "$file" "${whole_file_allowlist[@]}"; then
         continue
      fi

      grep_status=0
      hits="$(grep -HnE -e 'with[[:space:]]+Ada\.Text_IO' -e 'Ada\.Text_IO\.' "$file" 2>"$scan_err")" || grep_status=$?
      # grep: 0 = matches, 1 = legitimate no-match, >1 = a read error.
      if (( grep_status > 1 )); then
         printf 'error: cannot scan %s (grep exit %d):\n' "$file" "$grep_status" >&2
         sed 's/^/   /' "$scan_err" >&2
         exit 2
      fi

      while IFS= read -r hit; do
         [[ -z "$hit" ]] && continue
         content="${hit#*:*:}"
         trimmed="${content#"${content%%[![:space:]]*}"}"
         # Ignore comment-only lines (documentation may name the banned unit).
         if [[ "$trimmed" == --* ]]; then
            continue
         fi

         if is_in_allowlist "$file" "${flush_only_allowlist[@]}"; then
            # Flushing only: the with clause, the stream handles and Flush.
            if [[ "$content" =~ Ada\.Text_IO\.(Flush|Standard_Output|Standard_Error|File_Type) ]]; then
               continue
            fi
            if [[ "$trimmed" =~ ^with[[:space:]]+Ada\.Text_IO[[:space:]]*\;?[[:space:]]*$ ]]; then
               continue
            fi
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
      done <<<"$hits"
   done
fi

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
