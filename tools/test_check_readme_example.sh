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

# Fixtures contain literal backticks in single quotes on purpose.
# shellcheck disable=SC2016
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

# A block with unsynchronised content in a fence form that is not the canonical one:
# each must be rejected (the content would otherwise never be compared).
bogus_fence() {
   local name="$1" open="$2" close="$3" want="$4"
   new_case
   printf "\n%s\nbogus\n%s\n" "$open" "$close" >> "$CASE/README.md"
   run_check
   expect "$name" 1 "$want"
}
bogus_fence "capitalised \`\`\`Ada fence is rejected" '```Ada bogus.adb' '```' "code fence '\`\`\`Ada bogus.adb'"
bogus_fence "upper-case \`\`\`ADA fence is rejected" '```ADA bogus.adb' '```' "code fence '\`\`\`ADA bogus.adb'"
bogus_fence "four-backtick fence is rejected" '````ada bogus.adb' '````' "code fence '\`\`\`\`ada bogus.adb'"
bogus_fence "tilde fence is rejected" '~~~ada bogus.adb' '~~~' "code fence '~~~ada bogus.adb'"
bogus_fence "fence indented by two spaces is rejected" '  ```ada bogus.adb' '  ```' "code fence '  \`\`\`ada bogus.adb'"
bogus_fence "\`\`\`ada fence without a label is rejected" '```ada' '```' "code fence '\`\`\`ada'"
bogus_fence "\`\`\`ada fence with a trailing space is rejected" '```ada bogus.adb ' '```' "code fence '\`\`\`ada bogus.adb '"
bogus_fence "tilde fence with capitalised language is rejected" '~~~~Ada bogus.ads' '~~~~' "code fence '~~~~Ada bogus.ads'"

# An Ada block behind a container prefix cannot be compared: rejected whatever the prefix.
prefixed_fence() {
   local name="$1" prefix="$2" label="$3"
   new_case
   printf "\n%s\`\`\`ada %s\nbogus\n%s\`\`\`\n" "$prefix" "$label" "$prefix" >> "$CASE/README.md"
   run_check
   expect "$name" 1 "README.md:11:"
}
prefixed_fence "blockquote \`> \`\`\`ada x.adb\` is rejected" '> ' x.adb
prefixed_fence "blockquote without space is rejected" '>' x.adb
prefixed_fence "nested blockquote \`>>\` is rejected" '>> ' x.adb
prefixed_fence "bullet list item is rejected" '- ' x.adb
prefixed_fence "asterisk list item is rejected" '* ' x.adb
prefixed_fence "numbered list item is rejected" '1. ' x.adb
prefixed_fence "leading tab is rejected" $'\t' x.adb
prefixed_fence "four-space indent is rejected" '    ' x.adb
prefixed_fence "blockquote with the canonical label of a synced file is rejected" '> ' hello.adb

new_case
printf '\n> ```Ada bogus.adb\n> bogus\n> ```\n' >> "$CASE/README.md"
run_check
expect "blockquote \`> \`\`\`Ada bogus.adb\` is rejected" 1 "README.md:11:"

new_case
printf '\n> ~~~ada bogus.adb\n> bogus\n> ~~~\n' >> "$CASE/README.md"
run_check
expect "blockquote tilde fence is rejected" 1 "README.md:11:"

# Prose or fences that merely mention another word starting with "ada" stay valid.
new_case
printf '\n> ```adamant\n> x\n> ```\n' >> "$CASE/README.md"
run_check
expect "blockquote fence of another language (adamant) is accepted" 0 "matches its example source"

# The line of the offending fence is reported.
new_case
printf "\n\`\`\`Ada bogus.adb\nbogus\n\`\`\`\n" >> "$CASE/README.md"
run_check
expect "message gives the README line" 1 "README.md:11:"

# Fences of other languages are ignored, and so is Ada text nested in a longer fence.
new_case
printf '\n```bash\nalr build\n```\n\n~~~text\nplain\n~~~\n\n````markdown\n```ada bogus.adb\nbogus\n```\n````\n' >> "$CASE/README.md"
run_check
expect "other languages and nested fences are ignored" 0 "matches its example source"

# A bad block after a block of another language is still found (fence state is tracked).
new_case
printf '\n```bash\nalr build\n```\n\n```Ada bogus.adb\nbogus\n```\n' >> "$CASE/README.md"
run_check
expect "bad block after a bash block is rejected" 1 "code fence '\`\`\`Ada bogus.adb'"

# A closing fence shorter than the opening one does not close it: the following Ada
# block is still text and must not hide the unclosed canonical block.
new_case
printf 'Text.\n\n````ada hello.adb\n%s\n```\n' "$GOOD" > "$CASE/README.md"
run_check
expect "short closing fence does not close a four-backtick fence" 1 "code fence '\`\`\`\`ada hello.adb'"

# No README at all.
new_case
RC=0
CHECK_README_FILE="$CASE/missing.md" CHECK_README_SRC="$CASE/src" bash "$CHECK" > "$CASE/out.txt" 2>&1 || RC=$?
OUT="$CASE/out.txt"
expect "missing README exits 2" 2 "no README at"

# An empty source directory and a README without Ada blocks compare nothing: no success.
new_case
rm -f "$CASE/src/hello.adb"
printf "Text only, no code.\n" > "$CASE/README.md"
run_check
expect "empty src/ and no Ada block is rejected" 1 "nothing was compared"

# A README without Ada blocks next to a src/ file that has no block is still rejected.
new_case
printf "Text only, no code.\n" > "$CASE/README.md"
run_check
expect "src/ file without a block, no Ada block in README" 1 "hello.adb has no README block"

if [[ $failures -ne 0 ]]; then
   echo "test_check_readme_example: $failures of $case_no case(s) failed" >&2
   exit 1
fi
echo "test_check_readme_example: all $case_no cases passed"
