#!/usr/bin/env bash
# check_guide_outputs.sh
#
# Keep the output blocks a guide page displays equal to the output that its
# end-to-end scenario asserts. A scenario (bbt, .md) asserts the output of each
# program it runs:
#
#   ## Scenario: ...
#   - When I run `./bin/<program>`
#   - Then I get no error
#   - And the output is
#   ```
#   <expected output>
#   ```
#
# and the guide page displays that output in a fence whose info string names the
# program, after the word "output":
#
#   ```text <program> output
#   <displayed output>
#   ```
#
# Each scenario expectation must have exactly one labelled page block, and each
# labelled page block exactly one expectation. Violations (exit 1, the message on
# stderr; a diff of a mismatch too):
#   - a scenario expectation whose section names no ./bin/ program, or names one twice;
#   - a scenario expectation with no labelled page block of its program;
#   - a labelled page block with no scenario expectation of its program;
#   - a labelled page block that differs from its expectation;
#   - no scenario expectation, or no labelled page block, at all (nothing checked).
# Blank lines are ignored on both sides, as bbt does (--ignore_blank_lines); every
# other character is compared.
#
# Environment (the utf8_interop scenario sets them, relative to its example directory):
#   CHECK_GUIDE_PAGE      guide page (default: docs/guide/how-to/convert-text-at-the-boundary.md)
#   CHECK_GUIDE_SCENARIO  scenario .md (default: libs/common/examples/utf8_interop/tests/utf8_interop.md)
#
# Usage: tools/check_guide_outputs.sh
# Exit:  0 in sync; 1 on a violation; 2 when the page or the scenario is missing.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PAGE="${CHECK_GUIDE_PAGE:-$REPO_ROOT/docs/guide/how-to/convert-text-at-the-boundary.md}"
SCENARIO="${CHECK_GUIDE_SCENARIO:-$REPO_ROOT/libs/common/examples/utf8_interop/tests/utf8_interop.md}"

for f in "$PAGE" "$SCENARIO"; do
   if [[ ! -f "$f" ]]; then
      echo "check_guide_outputs: no file $f" >&2
      exit 2
   fi
done

rc=0
fail() {
   echo "check_guide_outputs: $*" >&2
   rc=1
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
EXPECT_DIR="$WORK/expect"
PAGE_DIR="$WORK/page"
mkdir -p "$EXPECT_DIR" "$PAGE_DIR"

# 1. The scenario: the fenced block after "- And the output is" of each section
#    that runs ./bin/<program> is that program's expected output.
while IFS=$'\t' read -r kind line_no text; do
   case "$kind" in
      NOPROG) fail "$SCENARIO:$line_no: the output expectation has no ./bin/ program in its section" ;;
      DUP) fail "$SCENARIO:$line_no: program $text has two output expectations" ;;
   esac
done < <(awk -v dir="$EXPECT_DIR" '
   /^## / { prog = ""; state = 0; next }
   /^- When I run `\.\/bin\// {
      prog = $0
      sub(/^- When I run `\.\/bin\//, "", prog)
      sub(/`.*$/, "", prog)
      next
   }
   /^- And the output is/ { state = 1; next }
   state == 1 && /^```/ {
      state = 2
      if (prog == "") { print "NOPROG\t" NR; state = 3; next }
      if (prog in seen) { print "DUP\t" NR "\t" prog; state = 3; next }
      seen[prog] = 1
      file = dir "/" prog
      printf "" > file
      next
   }
   state == 2 && /^```/ { state = 0; close(file); next }
   state == 2 { print > file; next }
   state == 3 && /^```/ { state = 0; next }
' "$SCENARIO")

# 2. The page: each fence "```text <program> output" holds one displayed output.
while IFS=$'\t' read -r kind line_no text; do
   case "$kind" in
      DUP) fail "$PAGE:$line_no: program $text has two displayed output blocks" ;;
      UNCLOSED) fail "$PAGE:$line_no: displayed output block $text has no closing fence" ;;
   esac
done < <(awk -v dir="$PAGE_DIR" '
   inside && /^```[ \t]*$/ { inside = 0; close(file); next }
   inside { print > file; next }
   /^```text [A-Za-z_][A-Za-z0-9_]* output[ \t]*$/ {
      prog = $2
      if (prog in seen) { print "DUP\t" NR "\t" prog; skip = 1; inside = 1; file = "/dev/null"; next }
      seen[prog] = 1
      file = dir "/" prog
      printf "" > file
      inside = 1
      next
   }
   END { if (inside) print "UNCLOSED\t" NR "\t" prog }
' "$PAGE")

# 3. Compare, blank lines ignored, each expectation with its displayed block.
expect_count=0
for expect in "$EXPECT_DIR"/*; do
   [[ -e "$expect" ]] || continue
   expect_count=$((expect_count + 1))
   prog="$(basename "$expect")"
   shown="$PAGE_DIR/$prog"
   if [[ ! -f "$shown" ]]; then
      fail "$prog: the scenario asserts an output the page does not display (no '\`\`\`text $prog output' block)"
      continue
   fi
   if ! cmp -s <(sed '/^$/d' "$expect") <(sed '/^$/d' "$shown"); then
      fail "$prog: the page's displayed output differs from the output $SCENARIO asserts"
      diff -u <(sed '/^$/d' "$expect") <(sed '/^$/d' "$shown") >&2 || true
   fi
done

page_count=0
for shown in "$PAGE_DIR"/*; do
   [[ -e "$shown" ]] || continue
   page_count=$((page_count + 1))
   prog="$(basename "$shown")"
   [[ -f "$EXPECT_DIR/$prog" ]] || fail "$prog: the page displays an output that $SCENARIO does not assert"
done

if (( expect_count == 0 )); then
   fail "$SCENARIO asserts no program output: nothing is checked"
fi
if (( page_count == 0 )); then
   fail "$PAGE has no '\`\`\`text <program> output' block: nothing is checked"
fi

if [[ $rc -eq 0 ]]; then
   echo "check_guide_outputs: $page_count displayed output(s) equal their scenario expectations"
fi
exit "$rc"
