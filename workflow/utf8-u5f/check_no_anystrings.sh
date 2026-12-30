#!/usr/bin/env bash
# check_no_anystrings.sh - U5f gate: no anystrings usage in the test code (libs/*/tests).
#
# Usage:
#   check_no_anystrings.sh              scan every tracked or untracked file under libs/*/tests
#   check_no_anystrings.sh FILE...      scan only the given files
#   check_no_anystrings.sh --self-test  check the scanner on built-in witness files
#
# A finding is a code line that contains String_Types, String_Type (whole word),
# Ada.Strings.Unbounded or anystring, case-insensitively. A mention inside a string
# literal counts (conservative).
#
# For .ads/.adb/.gpr files, the text of a comment is ignored: a "--" opens a comment only
# when it sits outside a string literal ("..." with "" as an escaped quote) and outside a
# character literal ('"', '-', ...). For any other file (.toml, .sh, .py, ...) no comment is
# removed: every line is scanned.
#
# Exit status: 0 no finding, 1 at least one finding, 2 usage or environment error.

set -euo pipefail

root=$(git rev-parse --show-toplevel)

# ERE applied to lower-cased code text (awk has no \b).
re='(^|[^a-z0-9_])string_types?([^a-z0-9_]|$)|ada[.]strings[.]unbounded|anystring'

# scan FILE...: print each finding as "name:line: text"; set the global total to their number.
scan() {
  local f rel out ada
  total=0
  for f in "$@"; do
    [ -f "$f" ] || continue
    # Skip binary files.
    grep -qI '' "$f" || continue
    rel=${f#"$root"/}
    case "$f" in
      *.ads | *.adb | *.gpr) ada=1 ;;
      *) ada=0 ;;
    esac
    out=$(awk -v name="$rel" -v re="$re" -v ada="$ada" '
      # code_of: the part of an Ada line before a comment, literals kept.
      function code_of(s,   n, i, c, out, instr) {
        n = length(s); out = ""; instr = 0; i = 1
        while (i <= n) {
          c = substr(s, i, 1)
          if (instr) {
            out = out c
            if (c == "\042") {
              if (substr(s, i + 1, 1) == "\042") { out = out c; i += 2; continue }
              instr = 0
            }
            i++
            continue
          }
          if (c == "\042") { instr = 1; out = out c; i++; continue }
          if (c == "\047" && substr(s, i + 2, 1) == "\047") { out = out substr(s, i, 3); i += 3; continue }
          if (c == "-" && substr(s, i + 1, 1) == "-") break
          out = out c
          i++
        }
        return out
      }
      {
        t = (ada == "1") ? code_of($0) : $0
        if (tolower(t) ~ re) printf "%s:%d: %s\n", name, FNR, $0
      }
    ' "$f")
    if [ -n "$out" ]; then
      printf '%s\n' "$out"
      total=$((total + $(printf '%s\n' "$out" | wc -l)))
    fi
  done
}

# self_test: each witness line is "expected_rc|file|content"; expected_rc 1 = finding, 0 = clean.
self_test() {
  local tmp n=0 bad=0 expect name content rc self
  self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
  tmp=$(mktemp -d)
  while IFS='|' read -r expect name content; do
    printf '%s\n' "$content" > "$tmp/$name"
    rc=0
    bash "$self" "$tmp/$name" > "$tmp/out" 2>&1 || rc=$?
    n=$((n + 1))
    if [ "$rc" != "$expect" ]; then
      echo "self-test FAIL: $name expected rc $expect, got $rc: $content"
      bad=$((bad + 1))
    fi
  done <<'EOF'
1|put_line.adb|   Put_Line ("--"); String_Types.Foo;
0|trailing.ads|X : Integer; -- String_Types
0|comment.ads|   -- String_Type
1|char_quote.adb|C : Character := '"'; Y : String_Type;
1|escaped.adb|S : String := "a""--b"; with String_Types;
1|literal.adb|Put ("String_Types")
1|witness.toml|# anystring
EOF
  rm -rf "$tmp"
  if [ "$bad" -gt 0 ]; then
    echo "check_no_anystrings: self-test $bad failure(s) out of $n"
    return 1
  fi
  echo "check_no_anystrings: self-test $n case(s) ok"
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
  exit $?
fi

if [ "$#" -eq 0 ]; then
  mapfile -t files < <(cd "$root" && git ls-files --cached --others --exclude-standard -- 'libs/*/tests/*' |
    sed "s|^|$root/|")
else
  files=("$@")
fi

scan ${files[@]+"${files[@]}"}
if [ "$total" -gt 0 ]; then
  echo "check_no_anystrings: $total finding(s)"
  exit 1
fi
echo "check_no_anystrings: 0 finding(s)"
exit 0
