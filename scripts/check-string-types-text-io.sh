#!/usr/bin/env bash
# T8d (ADR-0019): restrict String_Types.Text_IO to the Aclida.Terminal body.
#
# The anystrings backend's Text_IO is the actual encoding boundary; only
# libs/aclida_terminal/src/aclida-terminal.adb is allowed to import it.
# Any other file in libs/ that mentions String_Types.Text_IO is a
# violation of the ADR-0019 layering.
#
# Usage:
#   scripts/check-string-types-text-io.sh [root_dir]
#
# Exit codes:
#   0  clean
#   1  violation found
#   2  invalid invocation / scan could not be completed

set -euo pipefail

ALLOWED="libs/aclida_terminal/src/aclida-terminal.adb"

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

raw="$(mktemp)"; scan_err="$(mktemp)"; filtered="$(mktemp)"
trap 'rm -f "$raw" "$scan_err" "$filtered"' EXIT

grep_status=0
grep -rnE --include='*.ad?' \
   -e 'with[[:space:]]+String_Types\.Text_IO' \
   -e 'String_Types\.Text_IO\.' \
   "${roots[@]}" >"$raw" 2>"$scan_err" || grep_status=$?

# grep: 0 = matches, 1 = legitimate no-match, >1 = a read / enumeration error.
if (( grep_status > 1 )); then
   printf 'error: source scan failed (grep exit %d):\n' "$grep_status" >&2
   sed 's/^/   /' "$scan_err" >&2
   exit 2
fi

awk -F: -v allowed="$ALLOWED" '{
      file=$1
      sub(/^\.\//,"",file)
      line=$0
      sub(/^[^:]*:[^:]*:/,"",line)
      sub(/^[[:space:]]*/,"",line)
      if (line ~ /^--/) next
      if (file == allowed) next
      print
   }' "$raw" >"$filtered"

violations=()
read_lines_into violations <"$filtered"

if (( ${#violations[@]} > 0 )); then
   printf 'FAIL: String_Types.Text_IO referenced outside %s (ADR-0019).\n' "$ALLOWED" >&2
   printf 'Route writes through Aclida.Terminal.Emit / Emit_Line instead.\n\n' >&2
   for line in "${violations[@]}"; do
      printf '   %s\n' "$line" >&2
   done
   exit 1
fi

printf 'OK: String_Types.Text_IO confined to %s\n' "$ALLOWED"
exit 0
