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

set -euo pipefail

ALLOWED="libs/aclida_terminal/src/aclida-terminal.adb"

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
      -e 'with[[:space:]]+String_Types\.Text_IO' \
      -e 'String_Types\.Text_IO\.' \
      "${roots[@]}" |
   awk -F: -v allowed="$ALLOWED" '{
      file=$1
      sub(/^\.\//,"",file)
      line=$0
      sub(/^[^:]*:[^:]*:/,"",line)
      sub(/^[[:space:]]*/,"",line)
      if (line ~ /^--/) next
      if (file == allowed) next
      print
   }'
)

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
