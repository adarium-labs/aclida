#!/usr/bin/env bash
# check_no_anystrings.sh - U5f gate: no anystrings usage in the test code (libs/*/tests).
#
# Usage:
#   check_no_anystrings.sh              scan every tracked or untracked file under libs/*/tests
#   check_no_anystrings.sh FILE...      scan only the given files
#
# A finding is a code line (comment-only lines and the text after "--" are ignored) that
# contains String_Types, String_Type (whole word), Ada.Strings.Unbounded or anystring,
# case-insensitively.
#
# Exit status: 0 no finding, 1 at least one finding, 2 usage or environment error.

set -euo pipefail

root=$(git rev-parse --show-toplevel)

# ERE applied to lower-cased code text (awk has no \b).
re='(^|[^a-z0-9_])string_types?([^a-z0-9_]|$)|ada[.]strings[.]unbounded|anystring'

if [ "$#" -eq 0 ]; then
  mapfile -t files < <(cd "$root" && git ls-files --cached --others --exclude-standard -- 'libs/*/tests/*' |
    sed "s|^|$root/|")
else
  files=("$@")
fi

count=0
for f in ${files[@]+"${files[@]}"}; do
  [ -f "$f" ] || continue
  # Skip binary files.
  grep -qI '' "$f" || continue
  rel=${f#"$root"/}
  out=$(awk -v name="$rel" -v re="$re" '
    /^[ \t]*--/ { next }
    {
      t = $0
      sub(/--.*$/, "", t)
      if (tolower(t) ~ re) printf "%s:%d: %s\n", name, FNR, $0
    }
  ' "$f")
  if [ -n "$out" ]; then
    printf '%s\n' "$out"
    count=$((count + $(printf '%s\n' "$out" | wc -l)))
  fi
done

if [ "$count" -gt 0 ]; then
  echo "check_no_anystrings: $count finding(s)"
  exit 1
fi
echo "check_no_anystrings: 0 finding(s)"
exit 0
