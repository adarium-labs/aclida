#!/usr/bin/env bash
# test_check_readme_example.sh
#
# Regression tests of tools/check_readme_example.sh. Each case builds a
# throw-away README and source directory under a temporary directory (the
# repository README is never read or written) and checks the exit status and
# the message of the checker.
#
# Usage: tools/test_check_readme_example.sh
# Exit:  0 when every case passes; 1 otherwise.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$REPO_ROOT/tools/check_readme_example.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

GOOD='with Ada.Text_IO;
procedure Hello is
begin
   null;
end Hello;'

case_no=0
failures=0
CASE=""
RC=0
OUT=""

# new_case: a directory with src/hello.adb and a README whose only block matches it.
new_case() {
   case_no=$((case_no + 1))
   CASE="$WORK/case-$case_no"
   mkdir -p "$CASE/src"
   printf '%s\n' "$GOOD" > "$CASE/src/hello.adb"
   printf "Text.\n\n\`\`\`ada hello.adb\n%s\n\`\`\`\n" "$GOOD" > "$CASE/README.md"
}

run_check() {
   OUT="$CASE/out.txt"
   set +e
   CHECK_README_FILE="$CASE/README.md" CHECK_README_SRC="$CASE/src" bash "$CHECK" > "$OUT" 2>&1
   RC=$?
   set -e
}

# expect <case name> <expected RC> <message substring, or "-">
expect() {
   local name="$1" want_rc="$2" want_msg="$3" ok=1
   [[ "$RC" -eq "$want_rc" ]] || ok=0
   if [[ "$want_msg" != "-" ]] && ! grep -qF -- "$want_msg" "$OUT"; then ok=0; fi
   if [[ $ok -eq 1 ]]; then
      echo "ok    $name (RC $RC)"
   else
      echo "FAIL  $name: RC $RC, expected $want_rc, message '$want_msg'; output:"
      sed 's/^/      /' "$OUT"
      failures=$((failures + 1))
   fi
}

# Nominal case: in sync, exit 0.
new_case
run_check
expect "nominal: in sync" 0 "matches its example source"

# A label that resolves to an existing file outside src/ (the false green).
new_case
printf 'x\n' > "$CASE/x.gpr"
printf "\n\`\`\`ada ../x.gpr\nx\n\`\`\`\n" >> "$CASE/README.md"
run_check
expect "label ../x.gpr is rejected" 1 "code fence '\`\`\`ada ../x.gpr'"

# A label with another extension, even when the file exists.
new_case
printf 'x\n' > "$CASE/src/hello.gpr"
printf "\n\`\`\`ada hello.gpr\nx\n\`\`\`\n" >> "$CASE/README.md"
run_check
expect "label hello.gpr is rejected" 1 "code fence '\`\`\`ada hello.gpr'"

# A label with a directory part.
new_case
mkdir -p "$CASE/src/sub"
printf 'x\n' > "$CASE/src/sub/hello.adb"
printf "\n\`\`\`ada sub/hello.adb\nx\n\`\`\`\n" >> "$CASE/README.md"
run_check
expect "label sub/hello.adb is rejected" 1 "code fence '\`\`\`ada sub/hello.adb'"

# A label that occurs twice, the first block matching (the second one was never compared).
new_case
printf "\n\`\`\`ada hello.adb\n%s\n\`\`\`\n" "$GOOD" >> "$CASE/README.md"
run_check
expect "duplicate label is rejected" 1 "label hello.adb occurs more than once"

# A label with no file in src/.
new_case
printf "\n\`\`\`ada foo.adb\nx\n\`\`\`\n" >> "$CASE/README.md"
run_check
expect "label without a file is rejected" 1 "README block foo.adb has no file in src/"

# A source file with no block.
new_case
printf 'x\n' > "$CASE/src/extra.adb"
run_check
expect "source file without a block is rejected" 1 "extra.adb has no README block"

# A file of src/ that is not an Ada source.
new_case
printf 'x\n' > "$CASE/src/hello.gpr"
run_check
expect "non-Ada file in src/ is rejected" 1 "hello.gpr is not an Ada source"

# A file whose content differs from its block.
new_case
printf '%s\n' "${GOOD/Hello/Bye}" > "$CASE/src/hello.adb"
run_check
expect "content difference is rejected" 1 "hello.adb differs from its README block"

# A block without its closing fence.
new_case
printf 'Text.\n\n```ada hello.adb\n%s\n' "$GOOD" > "$CASE/README.md"
run_check
expect "unclosed block is rejected" 1 "README block hello.adb has no closing fence"

# No README at all.
new_case
CHECK_README_FILE="$CASE/missing.md" CHECK_README_SRC="$CASE/src" bash "$CHECK" > "$CASE/out.txt" 2>&1 || RC=$?
OUT="$CASE/out.txt"
expect "missing README exits 2" 2 "no README at"

if [[ $failures -ne 0 ]]; then
   echo "test_check_readme_example: $failures of $case_no case(s) failed" >&2
   exit 1
fi
echo "test_check_readme_example: all $case_no cases passed"
