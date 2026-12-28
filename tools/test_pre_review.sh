#!/usr/bin/env bash
# test_pre_review.sh
#
# Self-test of tools/pre_review.sh. Each case builds a throw-away git repository under a
# temporary directory (the repository of this checkout is never read or written), commits a
# change on a feature branch, runs the gate against main and checks the exact output line
# (and, where the whole gate outcome is known, the exit status).
#
# TRACE and FORMAT are neutralised here (PRE_REVIEW_MAKE=true, GNATFORMAT=true): they are
# exercised by the real gate, not by these fixtures.
#
# Usage: tools/test_pre_review.sh
# Exit:  0 when every case passes; 1 otherwise.

# shellcheck disable=SC2140 # long expected lines are wrapped: adjacent double-quoted pieces form one word
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GATE="$REPO_ROOT/tools/pre_review.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

export PRE_REVIEW_MAKE=true
export GNATFORMAT=true

# A gnatformat stub that reports every Ada file as not formatted, and exits 1 as --check does.
GNATFORMAT_STUB="$WORK/gnatformat-stub"
cat > "$GNATFORMAT_STUB" <<'STUB'
#!/usr/bin/env bash
for arg in "$@"; do
   case "$arg" in
      *.ad[sb]) echo "$arg is not correctly formatted" ;;
   esac
done
exit 1
STUB
chmod +x "$GNATFORMAT_STUB"

case_no=0
failures=0
REPO=""
OUT=""
RC=0
ALLOW=""

# new_repo: a repository with a base commit on main (one Ada spec, one baseline) and a
# feature branch checked out.
new_repo() {
   case_no=$((case_no + 1))
   REPO="$WORK/case-$case_no"
   mkdir -p "$REPO/libs/demo/src" "$REPO/libs/demo/tests/src" "$REPO/tools"
   git -C "$REPO" init -q -b main
   git -C "$REPO" config user.name "Pre Review Test"
   git -C "$REPO" config user.email "pre-review-test@example.invalid"
   git -C "$REPO" config commit.gpgsign false
   printf 'package Demo is\nend Demo;\n' > "$REPO/libs/demo/src/demo.ads"
   printf '%s\n' "$DEMO_BASE" > "$REPO/libs/demo/src/demo.adb"
   printf '{}\n' > "$REPO/tools/coverage_baseline.json"
   # The SPARK_Mode ratchet (SPARK-MODE) reads this list: both fixture units state no mode, so both are listed.
   printf 'libs/demo/src/demo.adb\nlibs/demo/src/demo.ads\n' > "$REPO/tools/spark_mode_baseline.txt"
   git -C "$REPO" add -A
   git -C "$REPO" commit -q -s -m "chore: base"
   git -C "$REPO" checkout -q -b feature
}

# commit [message]: commit the working tree on the feature branch, DCO signed.
commit() {
   git -C "$REPO" add -A
   git -C "$REPO" commit -q --allow-empty -s -m "${1:-feat(demo): change}"
}

# commit_tested: commit (default message) with a tagged companion test, so that TESTS passes and the RC of
# a MASKING case is the masking or convention check's own.
commit_tested() {
   printf '%s\n' "$TEST_TAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
   commit
}

# conv <path:line> <kind>: the text of the MASKING FAIL for an added unit without an explicit SPARK_Mode.
conv() {
   printf '%s added %s without an explicit SPARK_Mode (project convention): ' "$1" "$2"
   printf 'add %swith SPARK_Mode => On%s to the %s declaration or ' "'" "'" "$2"
   printf '%spragma SPARK_Mode (On);%s at the start of its declarations, then prove the crate' "'" "'"
}

# commit_with_message <message>: an empty commit whose message is exactly the given text.
commit_with_message() {
   local msg="$WORK/commit-message-$case_no"
   printf '%s\n' "$1" > "$msg"
   git -C "$REPO" commit -q --allow-empty -F "$msg"
}

# run_gate: run the gate in $REPO against main; sets OUT and RC.
run_gate() {
   set +e
   OUT="$(cd "$REPO" && PRE_REVIEW_ALLOW="$ALLOW" bash "$GATE" --base main 2>&1)"
   RC=$?
   set -e
   ALLOW=""
}

# expect <case name> <want RC> <exact output line>
expect() {
   local name="$1" want_rc="$2" want_line="$3" ok=1
   if [[ "$RC" -ne "$want_rc" ]]; then ok=0; fi
   if ! grep -qxF -- "$want_line" <<<"$OUT"; then ok=0; fi
   if [[ $ok -eq 1 ]]; then
      echo "ok    $name (RC $RC)"
   else
      echo "FAIL  $name: RC $RC, expected RC $want_rc and line: $want_line"
      while IFS= read -r out_line; do echo "      $out_line"; done <<<"$OUT"
      failures=$((failures + 1))
   fi
}

# Ada body fixtures. The base body has one comment line, so that a feature adding only a
# comment changes no code line.
DEMO_BASE='package body Demo is
   -- demo
end Demo;'
DEMO_COMMENT_ONLY='package body Demo is
   -- demo
   -- pragma Assume is not used here: a comment does not weaken a proof
end Demo;'
DEMO_ASSUME='package body Demo is
   procedure Check (Count : Integer) is
   begin
      pragma Assume (Count > 0);
   end Check;
end Demo;'
DEMO_CODE='package body Demo is
   procedure Nothing is
   begin
      null;
   end Nothing;
end Demo;'
TEST_TAGGED='package body Demo_Tests is
   procedure Test_Demo (T : in out AUnit.Test_Cases.Test_Case'"'"'Class) is
      --@covers llr_demo.1
      pragma Unreferenced (T);
   begin
      null;
   end Test_Demo;
end Demo_Tests;'
TEST_UNTAGGED='package body Demo_Tests is
   procedure Test_Demo (T : in out AUnit.Test_Cases.Test_Case'"'"'Class) is
      pragma Unreferenced (T);
   begin
      null;
   end Test_Demo;
end Demo_Tests;'

# --- COMMITS -----------------------------------------------------------------

new_repo
commit "feat(demo): add the demo body"
run_gate
expect "COMMITS PASS: Conventional subject and DCO, gate green" 0 \
   "PRE-REVIEW COMMITS PASS — 1 commit(s) with DCO sign-off and Conventional Commit subject"

new_repo
commit "Add demo"
short="$(git -C "$REPO" rev-parse --short=8 HEAD)"
run_gate
expect "COMMITS FAIL: subject not Conventional Commits" 1 \
   "PRE-REVIEW COMMITS FAIL — 1 of 1 commit(s) rejected: $short: subject not Conventional Commits"

# The DCO line is the one of tools/ci/check_dco.sh: short hash, subject, author name and address.
new_repo
git -C "$REPO" commit -q --allow-empty -m "feat(demo): change"
short7="$(git -C "$REPO" log -1 --format=%h HEAD)"
run_gate
expect "COMMITS FAIL: no Signed-off-by" 1 \
   "PRE-REVIEW COMMITS FAIL — no matching Signed-off-by (author name and address): $short7 feat(demo): change Pre "\
"Review Test <pre-review-test@example.invalid>"

new_repo
commit_with_message "feat(demo): change

Signed-off-by: Someone Else <other@example.org>"
short7="$(git -C "$REPO" log -1 --format=%h HEAD)"
run_gate
expect "COMMITS FAIL: Signed-off-by names another signer" 1 \
   "PRE-REVIEW COMMITS FAIL — no matching Signed-off-by (author name and address): $short7 feat(demo): change Pre "\
"Review Test <pre-review-test@example.invalid>"

new_repo
commit "feat(demo)!: drop the old api"
short="$(git -C "$REPO" rev-parse --short=8 HEAD)"
run_gate
expect "COMMITS FAIL: breaking marker in subject" 1 \
   "PRE-REVIEW COMMITS FAIL — 1 of 1 commit(s) rejected: $short: breaking marker '!' in subject"

# commit_with_trailer <co-author line>: a signed commit whose body carries the trailer.
commit_with_trailer() {
   local msg="$WORK/commit-message-$case_no"
   printf 'feat(demo): add the demo body\n\nSigned-off-by: Pre Review Test '\
'<pre-review-test@example.invalid>\n%s\n' "$1" > "$msg"
   git -C "$REPO" commit -q --allow-empty -F "$msg"
}

new_repo
commit_with_trailer "Co-Authored-By: Claude <noreply@anthropic.com>"
short="$(git -C "$REPO" rev-parse --short=8 HEAD)"
run_gate
expect "COMMITS FAIL: AI co-author trailer" 1 \
   "PRE-REVIEW COMMITS FAIL — 1 of 1 commit(s) rejected: $short: AI co-author trailer"

new_repo
commit_with_trailer "Co-authored-by: Jane Doe <jane.doe@example.org>"
run_gate
expect "COMMITS PASS: human co-author accepted" 0 \
   "PRE-REVIEW COMMITS PASS — 1 commit(s) with DCO sign-off and Conventional Commit subject"

# --- MASKING -----------------------------------------------------------------

new_repo
printf '%s\n' "$DEMO_COMMENT_ONLY" > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: a comment naming Assume is not a construct" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' "$DEMO_ASSUME" > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: pragma Assume located" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Assume (Count > 0);"

new_repo
printf '%s\n' "$DEMO_ASSUME" > "$REPO/libs/demo/src/demo.adb"
commit_tested
ALLOW="MASKING"
run_gate
expect "MASKING PASS: waived by PRE_REVIEW_ALLOW, location still listed" 0 \
   "PRE-REVIEW MASKING PASS — waived by PRE_REVIEW_ALLOW (MASKING): 1 location(s): libs/demo/src/demo.adb:4: "\
"pragma Assume (Count > 0);"

new_repo
printf '{"x": 1}\n' > "$REPO/tools/coverage_baseline.json"
commit_tested
run_gate
expect "MASKING FAIL: coverage baseline changed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 baseline file(s) changed: tools/coverage_baseline.json"

new_repo
mkdir -p "$REPO/spikes/demo/src"
printf '%s\n' "$DEMO_ASSUME" > "$REPO/spikes/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: spikes/ is outside the Ada scope" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check is' '   begin' \
   '      pragma Annotate (GNATprove,' '                       False_Positive, "reason");' \
   '      null;' '   end Check;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: GNATprove annotation split over two lines" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Annotate (GNATprove, '\
'False_Positive, "reason");'

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check (Count : Integer)' '     with SPARK_Mode =>' \
   '       Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: SPARK_Mode => Off split over two lines" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:3: with SPARK_Mode => Off;"

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check is' '   begin' \
   '      pragma Annotate' '        (Xcov, Exempt_On, "reason");' \
   '      null;' '   end Check;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: gnatcov exemption split over two lines" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Annotate (Xcov, Exempt_On, "reason");'

# Aspect forms on a declaration header (single line, ending in ';' or 'is'), and multi-line aspects.
new_repo
printf '%s\n' 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit_tested
run_gate
expect "MASKING FAIL: procedure P with SPARK_Mode => Off;" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P with SPARK_Mode => Off;"

new_repo
printf '%s\n' 'package body Demo with SPARK_Mode => Off is' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: package body X with SPARK_Mode => Off is" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:1: package body Demo with SPARK_Mode => Off is"

new_repo
printf '%s\n' 'package body Demo is' '   function F return Integer with SPARK_Mode => Off is' '   begin' '      '\
'return 1;' \
   '   end F;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: function F return T with SPARK_Mode => Off is" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: function F return Integer with SPARK_Mode "\
"=> Off is"

new_repo
printf '%s\n' 'package Demo is' '   procedure P' '     with' '       SPARK_Mode =>' '         Off,' \
   '       Pre => True;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit_tested
run_gate
expect "MASKING FAIL: aspect split over several lines on a header" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:4: SPARK_Mode => Off, Pre => True;"

new_repo
printf '%s\n' 'package Demo is' '   procedure P' '     with Annotate => (GNATprove, Intentional, "reason");' 'end '\
'Demo;' \
   > "$REPO/libs/demo/src/demo.ads"
commit_tested
run_gate
expect "MASKING FAIL: Annotate aspect on a header" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:3: with Annotate => (GNATprove, Intentional, '\
'"reason");'

new_repo
printf '%s\n' 'package body Demo is' '   -- pragma Assume (Count > 0);' '   -- procedure P with SPARK_Mode => '\
'Off;' 'end Demo;' \
   > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: commented-out masking constructs" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# A masking construct already on main, not touched by the feature, is not an added one.
new_repo
git -C "$REPO" checkout -q main
printf '%s\n' 'package body Demo is' '   procedure P with SPARK_Mode => Off is' '   begin' '      null;' '   end P;' \
   '   procedure Q is' '   begin' '      null;' '   end Q;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
git -C "$REPO" commit -q -a -s -m "chore: pre-existing masking"
git -C "$REPO" checkout -q feature
git -C "$REPO" rebase -q main
sed -i 's/^      null;$/      null; -- touched/' "$REPO/libs/demo/src/demo.adb"
sed -i '0,/-- touched/s/ -- touched//' "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: pre-existing masking, only another subprogram changed" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# String and character literals: a '--' or a pragma name inside one is not code.
new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "--"; pragma Assume (True);' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: pragma Assume after a string holding --" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: S : constant String := "--"; pragma Assume '\
'(True);'

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "pragma Assume (True);";' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: masking text inside a string literal" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "say ""pragma Assume (True);"" -- x";' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING PASS: string with escaped quotes around masking text" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "a""b"; pragma Assume (True);' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: pragma Assume after a string with an escaped quote" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: S : constant String := "a""b"; pragma '\
'Assume (True);'

new_repo
printf '%s\n' 'package body Demo is' "   C : constant Character := '\"'; pragma Assume (True);" 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: pragma Assume after the character literal '\"'" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: C : constant Character := '\"'; pragma "\
"Assume (True);"

new_repo
printf '%s\n' 'package body Demo is' "   C : constant Character := '-'; pragma Assume (True);" 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: pragma Assume after the character literal '-'" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: C : constant Character := '-'; pragma "\
"Assume (True);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (X'First > 0);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: attribute tick X'First is not a literal" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (X'First > 0);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (T'(1) = 1);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: qualified expression T'(1) is not a literal" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (T'(1) = 1);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (T'('a') = 'a');" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "MASKING FAIL: qualified character literal T'('a')" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (T'('a') = 'a');"

# Pre-existing masking in a statement that gains an unrelated line: a note, not a failure.
new_repo
git -C "$REPO" checkout -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer)' '     with SPARK_Mode => Off;' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.ads"
git -C "$REPO" commit -q -a -s -m "chore: pre-existing masking"
git -C "$REPO" checkout -q feature
git -C "$REPO" rebase -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' '     with SPARK_Mode '\
'=> Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit_tested
run_gate
expect "MASKING NEEDS-EVIDENCE: pre-existing masking, parameter added" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:4 pre-existing masking in a modified statement"
expect "MASKING PASS summary beside the note" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
git -C "$REPO" checkout -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer)' '     with SPARK_Mode => Off;' 'end '\
'Demo;' > "$REPO/libs/demo/src/demo.ads"
git -C "$REPO" commit -q -a -s -m "chore: pre-existing masking"
git -C "$REPO" checkout -q feature
git -C "$REPO" rebase -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' '     with SPARK_Mode '\
'=> Off;' \
   '   procedure Q with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit_tested
run_gate
expect "MASKING FAIL wins when an added construct and a note coexist" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:5: procedure Q with SPARK_Mode => Off;"
expect "MASKING note still listed beside the FAIL" 1 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:4 pre-existing masking in a modified statement"

# --- MASKING: reformatting of a pre-existing Off, and Off added to a body (O-Mask-1..3) -----------
# base_file <path> <line>...: commit the file on main, then move the feature branch onto main.
base_file() {
   local path="$1"
   shift
   git -C "$REPO" checkout -q main
   mkdir -p "$REPO/$(dirname "$path")"
   printf '%s\n' "$@" > "$REPO/$path"
   git -C "$REPO" add -A
   git -C "$REPO" commit -q -s --allow-empty -m "chore: base $path"
   git -C "$REPO" checkout -q feature
   git -C "$REPO" rebase -q main
}
# head_file <path> <line>...: write the file on the feature branch (committed by commit_tested).
head_file() {
   local path="$1"
   shift
   mkdir -p "$REPO/$(dirname "$path")"
   printf '%s\n' "$@" > "$REPO/$path"
}

# Rule A (reformatting): the same header, reflowed over fewer lines, is a note; a new one is a FAIL.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P' '     (A : Integer)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer) with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING reformatted spec header (3 lines to 1): note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:2 reformatted pre-existing masking"

new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure P' '     (A : Integer)' \
   '     with SPARK_Mode => Off is' '   begin' '      null;' '   end P;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure P (A : Integer) with SPARK_Mode => Off is' \
   '   begin' '      null;' '   end P;' 'end Demo;'
commit_tested
run_gate
expect "MASKING reformatted body header (3 lines to 1): note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:2 reformatted pre-existing masking"

# T2: a new declaration with Off.
new_repo
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: new declaration with Off" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P with SPARK_Mode => Off;"

# T3: Off added to an existing declaration without Off.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer);' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer) with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: Off added to an existing declaration" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P (A : Integer) with SPARK_Mode "\
"=> Off;"

# T4: On changed to Off.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => On;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: On changed to Off" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P with SPARK_Mode => Off;"

# T5: renamed subprogram, reflowed over one line, with Off.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer)' '     with SPARK_Mode => '\
'Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Q (A : Integer) with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: renamed and reflowed header with Off" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure Q (A : Integer) with SPARK_Mode "\
"=> Off;"

# T6: a pragma SPARK_Mode (Off) added in a body.
new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure P (A : Integer) is' '   begin' '      null;' \
   '   end P;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure P (A : Integer) is' '      pragma SPARK_Mode '\
'(Off);' \
   '   begin' '      null;' '   end P;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: pragma SPARK_Mode (Off) added" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:3: pragma SPARK_Mode (Off);"

# T7: an identical copy of an Off header added (HEAD count above BASE count).
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => Off;' \
   '   procedure P with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: identical copy of an Off header" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:3: procedure P with SPARK_Mode => Off;"

# T8: the Off header moved into a nested package (the scope changes).
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   package Inner is' '   end Inner;' \
   '   procedure P with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   package Inner is' '      procedure P with SPARK_Mode => Off;' \
   '   end Inner;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: Off header moved into a nested package" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:3: procedure P with SPARK_Mode => Off;"

# T9: the file holding the Off header is renamed (an added file for --no-renames).
new_repo
base_file libs/demo/src/old.ads 'package Demo with SPARK_Mode => On is' '   procedure P with SPARK_Mode => '\
'Off;' 'end Demo;'
git -C "$REPO" mv libs/demo/src/old.ads libs/demo/src/new.ads
commit_tested
run_gate
expect "MASKING FAIL: renamed file with the Off header" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/new.ads:2: procedure P with SPARK_Mode => Off;"

# T10: a string literal of the header changed (literals are exact).
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (S : String := "a") with SPARK_Mode => Off;' \
   'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (S : String := "b") with SPARK_Mode => Off;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: string literal of the header changed" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P (S : String := "b") with '\
'SPARK_Mode => Off;'

# T11: a second masking construct added to the same header.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P' '     with SPARK_Mode => Off,' \
   '          Annotate => (GNATprove, False_Positive, "reason");' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: Off and an Annotate in one header" 1 \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:3: with SPARK_Mode => Off, Annotate => '\
'(GNATprove, False_Positive, "reason");'

# T12: a profile with ';' between parameters: reflowed is a note, renamed is a FAIL.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer; B : Integer) with SPARK_Mode => Off;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING reflowed profile with ';' between parameters: note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:2 reformatted pre-existing masking"

new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Q (A : Integer; B : Integer) with SPARK_Mode => Off;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING renamed profile with ';' between parameters: FAIL" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure Q (A : Integer; B : Integer) "\
"with SPARK_Mode => Off;"

# --- Rule B: Off added to a body whose subprogram had Off in its spec (O-Mask-2) -----------------
# B1: the body gains Off, the spec keeps Off (types changed on both sides).
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING body Off under a spec Off in BASE: note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:2 body Off under a spec Off in BASE"

# B2: the BASE spec has no Off.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type);' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off;' \
   'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: body Off, BASE spec without Off" 1 \
   "PRE-REVIEW MASKING FAIL — 2 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is; libs/demo/src/demo.ads:2: procedure Check (Count : UTF_8_String) with SPARK_Mode => Off;"

# B3: the spec exists in HEAD only.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: body Off, spec added in HEAD only" 1 \
   "PRE-REVIEW MASKING FAIL — 2 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is; libs/demo/src/demo.ads:2: procedure Check (Count : UTF_8_String) with SPARK_Mode => Off;"

# B4: an overload with changed types: the same name is not unique, so no reclassification.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' '   procedure Check (Count : Integer; Extra : Integer);' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' '   procedure Check (Count : Integer; Extra : Integer);' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: overloaded name with changed types" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is"

# B5: a parameter name changed, then a parameter mode changed.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Value : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Value : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: parameter name changed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Value : UTF_8_String) "\
"with SPARK_Mode => Off is"

new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : in out UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : in out UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end '\
'Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: parameter mode changed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : in out "\
"UTF_8_String) with SPARK_Mode => Off is"

# B6: the result type changed.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   function Check (Count : String_Type) return Boolean' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   function Check (Count : String_Type) return Boolean is' \
   '   begin' '      return True;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   function Check (Count : UTF_8_String) return Integer' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   function Check (Count : UTF_8_String) return Integer with SPARK_Mode => Off is' '   begin' '      return 1;' \
   '   end Check;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: result type changed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: function Check (Count : UTF_8_String) "\
"return Integer with SPARK_Mode => Off is"

# B7: the BASE body had On.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : String_Type) with SPARK_Mode => On is' '   begin' '      null;' '   end '\
'Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: BASE body had On" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is"

# B8: no separate spec in BASE or HEAD.
new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: body without a separate spec" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is"

# B9: the HEAD spec is no longer Off.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String);' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: HEAD spec no longer Off" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Check (Count : UTF_8_String) "\
"with SPARK_Mode => Off is"

# B10: the body moves within the file (an apply-style reordering): still a note.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' '   procedure Other is' '   begin' '      null;' '   end Other;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Other is' '   begin' '      null;' '   end '\
'Other;' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING body moved within the file: note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:6 body Off under a spec Off in BASE"

# B11: the subprogram is renamed in the spec and the body: the name is part of the match.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' '   begin' \
   '      null;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Verify (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Verify (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Verify;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: body and spec renamed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: procedure Verify (Count : UTF_8_String) "\
"with SPARK_Mode => Off is"

# The masking reader failing is a FAIL of its file, never a pass: a shim that fails on that program only.
REAL_AWK="$(command -v awk)"
SHIM_MASK="$WORK/awk-shim-mask"
mkdir -p "$SHIM_MASK"
{
   cat <<'SHIM_BODY'
#!/usr/bin/env bash
case "$*" in
   *stmt_end*) exit 2 ;;
esac
SHIM_BODY
   printf 'exec %q "$@"\n' "$REAL_AWK"
} > "$SHIM_MASK/awk"
chmod +x "$SHIM_MASK/awk"
new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
PATH="$SHIM_MASK:$PATH" run_gate
expect "MASKING reader failure: the file FAILs" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads: masking analysis failed "\
"(a reader or the classifier exited non-zero)"

# F1: a header moved from one subprogram body to another of the same package is not a reformatting (the
# enclosing subprogram is part of the match): FAIL. A reflow inside a subprogram body is FAIL too.
new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' \
   '      procedure P with SPARK_Mode => Off is' '      begin' '         null;' '      end P;' \
   '   begin' '      null;' \
   '   end Q;' '   procedure R is' '   begin' \
   '      null;' '   end R;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '   begin' '      null;' '   end Q;' \
   '   procedure R is' '      procedure P with SPARK_Mode => Off is' '      begin' '         null;' '      end P;' \
   '   begin' '      null;' '   end R;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: header moved to another subprogram body" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:7: procedure P with SPARK_Mode => Off is"

new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' \
   '      procedure P with SPARK_Mode => Off is' '      begin' '         null;' '      end P;' \
   '   begin' '      null;' \
   '   end Q;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '      procedure P' \
   '        with SPARK_Mode => Off is' '      begin' '         null;' '      end P;' '   begin' '      null;' \
   '   end Q;' 'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: reflow of a header inside a subprogram body" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: with SPARK_Mode => Off is"

# F2: a BASE body whose declarative part holds a SPARK_Mode pragma is not admissible for rule B: FAIL.
for form in '(On)' '' '(Off)'; do
   new_repo
   base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
      '     with SPARK_Mode => Off;' 'end Demo;'
   base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' \
      "      pragma SPARK_Mode $form;" '   begin' '      null;' '   end Check;' 'end Demo;'
   head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
      '     with SPARK_Mode => Off;' 'end Demo;'
   head_file libs/demo/src/demo.adb 'package body Demo is' \
      '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
      'end Demo;'
   commit_tested
   run_gate
   expect "MASKING FAIL: BASE body declares pragma SPARK_Mode $form" 1 \
      "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: "\
"procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is"
done

# F1 r2: an unnamed "end;" closes the innermost frame of any kind (package, subprogram body, block), so the
# scope of a later header stays qualified and rule A still sees a reformatting. A closing "end Name;" too.
for closer in 'end;' 'end Demo;'; do
   new_repo
   base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure P (A : Integer;' \
      '                B : Integer)' '     with SPARK_Mode => Off;' "$closer"
   head_file libs/demo/src/demo.adb 'package body Demo is' \
      '   procedure P (A : Integer; B : Integer) with SPARK_Mode => Off;' "$closer"
   commit_tested
   run_gate
   expect "MASKING package body closed by '$closer': reformatted header is a note" 0 \
      "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:2 reformatted pre-existing masking"
done
for closer in 'end;' 'end Q;'; do
   new_repo
   base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '   begin' '      null;' \
      "   $closer" '   procedure P (A : Integer;' '                B : Integer)' '     with SPARK_Mode => Off;' \
      'end Demo;'
   head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '   begin' '      null;' \
      "   $closer" '   procedure P (A : Integer; B : Integer) with SPARK_Mode => Off;' 'end Demo;'
   commit_tested
   run_gate
   expect "MASKING subprogram closed by '$closer': reformatted header after it is a note" 0 \
      "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:6 reformatted pre-existing masking"
done
new_repo
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '   begin' '      declare' '      begin' \
   '         null;' '      end;' '   end Q;' '   procedure P (A : Integer;' '                B : Integer)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Q is' '   begin' '      declare' '      begin' \
   '         null;' '      end;' '   end Q;' \
   '   procedure P (A : Integer; B : Integer) with SPARK_Mode => Off;' 'end Demo;'
commit_tested
run_gate
expect "MASKING block closed by 'end;': reformatted header after it is a note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:9 reformatted pre-existing masking"

# F2 r2: a pragma SPARK_Mode in a nested subprogram Q of the BASE body marks Q, not the enclosing body P:
# rule B stays admissible for P. A pragma directly in P keeps the FAIL (F2 above).
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' '   procedure Check (Count : String_Type) is' \
   '      procedure Q is' '         pragma SPARK_Mode (On);' '      begin' '         null;' '      end Q;' \
   '   begin' '      Q;' '   end Check;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' \
   '      procedure Q is' '         pragma SPARK_Mode (On);' '      begin' '         null;' '      end Q;' \
   '   begin' '      Q;' '   end Check;' 'end Demo;'
commit_tested
run_gate
expect "MASKING body Off, pragma only in a nested subprogram of the BASE body: note" 0 \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.adb:2 body Off under a spec Off in BASE"

# M6 r2: a BASE body whose header states SPARK_Mode as an aspect (any value, none, among other aspects, on one
# line or several, types changed or not) is not admissible for rule B: FAIL.
for form in 'with SPARK_Mode => On' 'with SPARK_Mode => Off' 'with SPARK_Mode' 'with Pre => True, SPARK_Mode => On' \
   'multi'; do
   for types in String_Type UTF_8_String; do
      # An identical Off header adds no line: nothing to classify.
      if [[ "$form" == 'with SPARK_Mode => Off' && "$types" == UTF_8_String ]]; then continue; fi
      new_repo
      base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
         '     with SPARK_Mode => Off;' 'end Demo;'
      if [[ "$form" == multi ]]; then
         base_file libs/demo/src/demo.adb 'package body Demo is' "   procedure Check (Count : $types)" \
            '     with Pre => True,' '          SPARK_Mode => On is' '   begin' '      null;' '   end Check;' \
            'end Demo;'
      else
         base_file libs/demo/src/demo.adb 'package body Demo is' "   procedure Check (Count : $types) $form is" \
            '   begin' '      null;' '   end Check;' 'end Demo;'
      fi
      head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
         '     with SPARK_Mode => Off;' 'end Demo;'
      head_file libs/demo/src/demo.adb 'package body Demo is' \
         '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' \
         '   end Check;' 'end Demo;'
      commit_tested
      run_gate
      expect "MASKING FAIL: BASE body aspect '$form', BASE type $types" 1 \
         "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: "\
"procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is"
   done
done

# M6 r2: the only BASE match is a declaration (no body frame opens) that carries the aspect: the header text
# states a SPARK_Mode, so the match is not a body without one: FAIL.
new_repo
base_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : String_Type)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
base_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : String_Type) with SPARK_Mode => On;' 'end Demo;'
head_file libs/demo/src/demo.ads 'package Demo is' '   procedure Check (Count : UTF_8_String)' \
   '     with SPARK_Mode => Off;' 'end Demo;'
head_file libs/demo/src/demo.adb 'package body Demo is' \
   '   procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is' '   begin' '      null;' '   end Check;' \
   'end Demo;'
commit_tested
run_gate
expect "MASKING FAIL: BASE declaration with SPARK_Mode aspect, no body" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: "\
"procedure Check (Count : UTF_8_String) with SPARK_Mode => Off is"

# --- MASKING: SPARK_Mode of an added unit (project convention, decision O-Tool-8) ----------
# An added unit under libs/*/src/ states its SPARK_Mode explicitly; Off is the masking regex's business.
# commit_tested adds a tagged companion test, so TESTS passes and each RC below is the gate's own.

new_repo
printf '%s\n' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: added spec without a mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
printf '%s\n' 'package body Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode FAIL: body without a mode, spec On (no inheritance)" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.adb:1 'package body')"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
printf '%s\n' 'package body Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: body states its own On" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Extra is' '   pragma SPARK_Mode (On);' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: body with a leading pragma SPARK_Mode" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Demo with SPARK_Mode => On is' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
printf '%s\n' 'package Demo.Kid is' 'end Demo.Kid;' > "$REPO/libs/demo/src/demo-kid.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: child spec without a mode, parent On (no inheritance)" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/demo-kid.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Demo with SPARK_Mode => On is' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
printf '%s\n' 'private package Demo.Priv is' 'end Demo.Priv;' > "$REPO/libs/demo/src/demo-priv.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: private child spec without a mode, parent On" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/demo-priv.ads:1 'private package spec')"

new_repo
printf '%s\n' 'procedure Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: library subprogram spec without a mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'subprogram spec')"

new_repo
printf '%s\n' 'procedure Extra is' 'begin' '   null;' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode FAIL: library subprogram body without a mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.adb:1 'subprogram body')"

new_repo
printf '%s\n' 'generic' '   type T is private;' 'package Extra with SPARK_Mode => On is' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: generic package with its own On" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'generic' '   type T is private;' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: generic package without a mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'generic package spec')"

new_repo
printf '%s\n' 'generic' '   with procedure Callback;' 'package Extra with SPARK_Mode => On is' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: formal with procedure does not stand for the unit" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'generic' '   with procedure Callback;' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: only a formal with procedure, no unit mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'generic package spec')"

new_repo
printf '%s\n' 'package Extra is' '   pragma Warnings (On);' '   pragma SPARK_Mode (On);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: pragma SPARK_Mode after another pragma" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# pragma Warnings (Off) is a masking construct on its own: the convention is met, the regex still reports it.
new_repo
printf '%s\n' 'package Extra is' '   pragma Warnings (Off);' '   pragma SPARK_Mode (On);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS, masking FAIL: pragma Warnings (Off) before the mode" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/extra.ads:2: pragma Warnings (Off);"

new_repo
printf '%s\n' 'package Extra is' '   procedure P (A : Integer;' '                B : Integer)' \
   '     with SPARK_Mode => On;' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: aspect on a nested profile is not the unit's mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'procedure Extra (A : Integer;' '                 B : Integer)' '  with SPARK_Mode =>' '    On;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: multi-line aspect after a profile with ';'" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'procedure Extra (A : Integer; B : Integer) with SPARK_Mode => On is' 'begin' '   null;' \
   'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: body profile with ';' and an aspect" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'procedure Extra is' '   pragma SPARK_Mode;' 'begin' '   null;' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: pragma SPARK_Mode without argument is On" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Extra is' '   -- SPARK_Mode => On' '   S : constant String := "SPARK_Mode => On";' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: mode only in a comment or a string" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Extra is' '   procedure P with SPARK_Mode => On;' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: mode only on a nested declaration" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Extra is' '   type T is range 1 .. 2;' '   pragma SPARK_Mode (On);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: pragma after a declaration is not the leading section" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Extra is' 'private' '   pragma SPARK_Mode (On);' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode FAIL: mode in the private part only" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/extra.ads:1 'package spec')"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'private' '   pragma SPARK_Mode (On);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: visible On, private part On" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => Off is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode Off: masking FAIL, no convention FAIL" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/extra.ads:1: package Extra with SPARK_Mode => Off is"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => Off is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
ALLOW="MASKING"
run_gate
waived_off="PRE-REVIEW MASKING PASS — waived by PRE_REVIEW_ALLOW (MASKING): 1 location(s): "
waived_off+="libs/demo/src/extra.ads:1: package Extra with SPARK_Mode => Off is"
expect "SPARK_Mode Off waived by PRE_REVIEW_ALLOW=MASKING" 0 "$waived_off"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: configuration pragma before the unit" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# Context clauses of every kind (limited, private) come before the unit and are not the unit.
new_repo
printf '%s\n' 'private with Ada.Containers;' 'package Extra with SPARK_Mode => On is' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: private with clause before the unit" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# A library-level generic instantiation takes no SPARK_Mode aspect: only a configuration pragma before the unit
# states it. On (or no argument) passes, Off is the masking regex's business, no pragma is undetermined.
PASS_LINE="PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"
inst_line="PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined "
inst_line+="(generic instantiation without a configuration pragma SPARK_Mode before the unit, "
inst_line+="write pragma SPARK_Mode (On); ahead of it)"

new_repo
printf '%s\n' 'package Extra is new Generic_Pkg;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: package instantiation without a configuration pragma" 1 "$inst_line"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: package instantiation after pragma SPARK_Mode (On)" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'pragma SPARK_Mode;' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: package instantiation after pragma SPARK_Mode without argument" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'with Generic_Pkg;' 'pragma SPARK_Mode (On);' 'package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: pragma among the context clauses before the instantiation" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'pragma SPARK_Mode (Off);' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode Off: instantiation after pragma SPARK_Mode (Off) is a masking FAIL" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/extra.ads:1: pragma SPARK_Mode (Off);"

new_repo
printf '%s\n' 'pragma SPARK_Mode (Off);' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
ALLOW="MASKING"
run_gate
waived_inst="PRE-REVIEW MASKING PASS — waived by PRE_REVIEW_ALLOW (MASKING): 1 location(s): "
waived_inst+="libs/demo/src/extra.ads:1: pragma SPARK_Mode (Off);"
expect "SPARK_Mode Off: instantiation after pragma SPARK_Mode (Off) waived by PRE_REVIEW_ALLOW=MASKING" 0 \
   "$waived_inst"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'procedure Extra is new Generic_Proc (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: procedure instantiation after pragma SPARK_Mode (On)" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'function Extra is new Generic_Func (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: function instantiation after pragma SPARK_Mode (On)" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'procedure Extra is new Generic_Proc (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: procedure instantiation without a configuration pragma" 1 "$inst_line"

new_repo
printf '%s\n' '-- pragma SPARK_Mode (On);' 'package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
comment_line="${inst_line//extra.ads:1/extra.ads:2}"
expect "SPARK_Mode undetermined: instantiation with the pragma only in a comment" 1 "$comment_line"

new_repo
printf '%s\n' 'pragma SPARK_Mode (Auto);' 'package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
auto_line="PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:2 unit SPARK_Mode undetermined "
auto_line+="(SPARK_Mode value is not on or off)"
expect "SPARK_Mode undetermined: instantiation after a pragma value that is neither On nor Off" 1 "$auto_line"

# A pragma SPARK_Mode has three legal forms (no argument, (On), (Off)); "=>" is the aspect association, not a
# pragma form: it is undetermined wherever a pragma is read (configuration pragma, head of a section).
notval_line="PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:%s unit SPARK_Mode undetermined "
notval_line+="(SPARK_Mode value is not on or off)"

new_repo
printf '%s\n' 'pragma SPARK_Mode => On;' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
# shellcheck disable=SC2059 # notval_line is the format
expect "SPARK_Mode undetermined: pragma SPARK_Mode => On before an instantiation" 1 "$(printf "$notval_line" 2)"

new_repo
printf '%s\n' 'pragma SPARK_Mode => On;' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
# shellcheck disable=SC2059 # notval_line is the format
expect "SPARK_Mode undetermined: pragma SPARK_Mode => On as configuration pragma of a spec" 1 \
   "$(printf "$notval_line" 2)"

new_repo
printf '%s\n' 'package Extra is' '   pragma SPARK_Mode => On;' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
# shellcheck disable=SC2059 # notval_line is the format
expect "SPARK_Mode undetermined: pragma SPARK_Mode => On at the head of a section" 1 "$(printf "$notval_line" 1)"

new_repo
printf '%s\n' 'pragma SPARK_Mode => On;' 'pragma SPARK_Mode (On);' 'package Extra is' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
# shellcheck disable=SC2059 # notval_line is the format
expect "SPARK_Mode undetermined: a later valid configuration pragma does not rescue an invalid one" 1 \
   "$(printf "$notval_line" 3)"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On, Off);' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
# shellcheck disable=SC2059 # notval_line is the format
expect "SPARK_Mode undetermined: pragma SPARK_Mode with two arguments" 1 "$(printf "$notval_line" 2)"

new_repo
printf '%s\n' 'pragma spark_mode ( on ) ;' 'package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: lower case and free blanks in pragma spark_mode ( on ) ;" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'pragma SPARK_Mode(On);' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: pragma SPARK_Mode(On); without a blank" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'package Extra is' '   pragma spark_mode ( ON ) ;' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: lower and upper case pragma at the head of a section" 0 "$PASS_LINE"

# Instantiations: the pragma text only inside a string literal, the pragma after the unit, a body file, a
# private instantiation.
new_repo
printf '%s\n' 'pragma Annotate (Doc, "pragma SPARK_Mode (On);");' 'package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: instantiation with the pragma only inside a string literal" 1 "$comment_line"

new_repo
printf '%s\n' 'package Extra is new Generic_Pkg (Integer);' 'pragma SPARK_Mode (On);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: pragma placed after the instantiation" 1 "$inst_line"

# The extension does not matter to the reader: an instantiation in a .adb is read like one in a .ads.
adb_line="${inst_line//extra.ads/extra.adb}"
new_repo
printf '%s\n' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode undetermined: instantiation in a .adb without a configuration pragma" 1 "$adb_line"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: instantiation in a .adb after pragma SPARK_Mode (On)" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'private package Extra is new Generic_Pkg (Integer);' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: private package instantiation without a configuration pragma" 1 "$inst_line"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'private package Extra is new Generic_Pkg (Integer);' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: private package instantiation after pragma SPARK_Mode (On)" 0 "$PASS_LINE"

# The reader (awk) failing is an explicit FAIL, never a pass: a shim that fails on the reader's program only.
SHIM="$WORK/awk-shim"
mkdir -p "$SHIM"
REAL_AWK="$(command -v awk)"
{
   cat <<'SHIM_BODY'
#!/usr/bin/env bash
case "$*" in
   *spark_mode.awk*) exit 2 ;;
esac
SHIM_BODY
   printf 'exec %q "$@"\n' "$REAL_AWK"
} > "$SHIM/awk"
chmod +x "$SHIM/awk"
new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
PATH="$SHIM:$PATH" run_gate
expect "SPARK_Mode undetermined: the reader fails" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (reader failed)"

# Aspect on the header AND pragma that starts the section: the header wins, a contradiction is not reported as such.
new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' '   pragma SPARK_Mode (On);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: header aspect and section pragma, same value" 0 "$PASS_LINE"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' '   pragma SPARK_Mode (Off);' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode header On, section Off: the convention passes, the Off pragma is a masking FAIL" 1 \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/extra.ads:2: pragma SPARK_Mode (Off);"

new_repo
printf '%s\n' 'package Extra renames Demo;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: renaming" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (renaming)"

new_repo
printf '%s\n' 'procedure Extra is separate;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode undetermined: body stub" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.adb:1 unit SPARK_Mode undetermined (body stub)"

new_repo
printf '%s\n' 'package Extra' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: unterminated declaration" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (unterminated declaration)"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => Auto is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
value_line="PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined "
value_line+="(SPARK_Mode value is not on or off)"
expect "SPARK_Mode undetermined: a value that is neither On nor Off" 1 "$value_line"

new_repo
printf '%s\n' 'procedure Extra is abstract;' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: abstract subprogram" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (abstract subprogram)"

new_repo
printf '%s\n' 'separate procedure Sub is' 'begin' '   null;' 'end Sub;' > "$REPO/libs/demo/src/extra.adb"
commit_tested
run_gate
expect "SPARK_Mode undetermined: separate without a parent name" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.adb:1 unit SPARK_Mode undetermined (separate without a parent name)"

new_repo
printf '%s\n' '-- a comment only: no unit' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: no unit declaration in the file" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (no unit declaration)"

# A separate subunit: its own declarative part must state the mode (no inheritance from the parent).
new_repo
printf '%s\n' 'separate (Demo)' 'procedure Sub is' '   pragma SPARK_Mode (On);' 'begin' '   null;' 'end Sub;' \
   > "$REPO/libs/demo/src/demo-sub.adb"
commit_tested
run_gate
expect "SPARK_Mode PASS: subunit with a leading pragma SPARK_Mode" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'separate (Demo)' 'procedure Sub is' 'begin' '   null;' 'end Sub;' > "$REPO/libs/demo/src/demo-sub.adb"
commit_tested
run_gate
expect "SPARK_Mode FAIL: subunit without a mode" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/demo-sub.adb:1 'subunit')"

# A rename is an added file (--no-renames): the renamed body has no mode of its own.
new_repo
git -C "$REPO" mv libs/demo/src/demo.adb libs/demo/src/renamed.adb
commit_tested
run_gate
expect "SPARK_Mode FAIL: renamed body is an added file" 1 \
   "PRE-REVIEW MASKING FAIL — $(conv libs/demo/src/renamed.adb:1 'package body')"

# A gitlink (submodule entry) cannot be read as a blob: an explicit FAIL, never a guess.
new_repo
printf '%s\n' "$TEST_TAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
git -C "$REPO" add libs/demo/tests/src/demo_tests.adb
git -C "$REPO" update-index --add --cacheinfo "160000,$(git -C "$REPO" rev-parse HEAD),libs/demo/src/sub.ads"
# No "git add -A" here: with no worktree directory behind it, the gitlink would be staged as deleted.
git -C "$REPO" commit -q -s -m "feat(demo): add a gitlink"
run_gate
expect "SPARK_Mode FAIL: added path that git cannot read as a blob" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/sub.ads:1 cannot read the HEAD blob"

# An old file that is only modified keeps its state: not checked by the convention.
new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
commit_tested
run_gate
expect "SPARK_Mode unchanged: old body without a mode, only modified" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# Added units under tests/ and examples/ are out of scope.
new_repo
printf '%s\n' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/tests/src/extra.ads"
mkdir -p "$REPO/libs/demo/examples"
printf '%s\n' 'procedure Extra is' 'begin' '   null;' 'end Extra;' > "$REPO/libs/demo/examples/extra.adb"
commit
run_gate
expect "SPARK_Mode scope: added units under tests/ and examples/ are not checked" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf 'package Extra with SPARK_Mode => On is\r\nend Extra;\r\n' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode PASS: CRLF line endings do not hide the mode" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf 'package Extra is\000\nend Extra;\n' > "$REPO/libs/demo/src/extra.ads"
commit_tested
run_gate
expect "SPARK_Mode undetermined: binary unit is reported, not skipped" 1 \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit SPARK_Mode undetermined (binary file)"

# --- TESTS -------------------------------------------------------------------

new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "TESTS FAIL: Ada source changed, no test changed" 1 \
   "PRE-REVIEW TESTS FAIL — 1 Ada source file(s) changed without a test change: libs/demo/src/demo.adb"

new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
printf '%s\n' "$TEST_TAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
commit
run_gate
expect "TESTS PASS: source and tagged test change together" 0 \
   "PRE-REVIEW TESTS PASS — 1 source file(s), 1 test file(s) changed; 1 added test procedure(s), all tagged"

new_repo
printf '%s\n' "$TEST_UNTAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
commit
run_gate
expect "TESTS FAIL: added test procedure without --@covers" 1 \
   "PRE-REVIEW TESTS FAIL — 1 added test procedure(s) without --@covers: libs/demo/tests/src/demo_tests.adb:2 "\
"Test_Demo"

# --- TREE --------------------------------------------------------------------

new_repo
commit
printf 'draft\n' > "$REPO/dirty.txt"
run_gate
expect "TREE FAIL: uncommitted file" 1 \
   "PRE-REVIEW TREE FAIL — 1 uncommitted path(s), e.g. ?? dirty.txt"

# --- FORMAT ------------------------------------------------------------------

new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
printf '%s\n' "$TEST_TAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
commit
export GNATFORMAT="$GNATFORMAT_STUB"
run_gate
export GNATFORMAT=true
expect "FORMAT FAIL: gnatformat --check reports a changed Ada file" 1 \
   "PRE-REVIEW FORMAT FAIL — not gnatformat-clean: libs/demo/src/demo.adb is not correctly formatted; "\
"libs/demo/tests/src/demo_tests.adb is not correctly formatted (run gmake format)"

# --- TRACE -------------------------------------------------------------------

new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
printf '%s\n' "$TEST_TAGGED" > "$REPO/libs/demo/tests/src/demo_tests.adb"
commit
export PRE_REVIEW_MAKE=false
run_gate
export PRE_REVIEW_MAKE=true
expect "TRACE FAIL: make validate-reqs fails" 1 \
   "PRE-REVIEW TRACE FAIL — make validate-reqs failed (no output)"

# --- make target -------------------------------------------------------------

# The real Makefile, run in a fixture that holds the gate script: the output of `make pre-review`
# is the gate's lines only, the recipe is not echoed. PRE_REVIEW_SELFTESTS is emptied: the
# self-tests read the real clone (its history), not this fixture; the next case covers them.
new_repo
mkdir -p "$REPO/tools/ci"
cp "$GATE" "$REPO/tools/pre_review.sh"
cp "$REPO_ROOT/tools/spark_mode.awk" "$REPO/tools/spark_mode.awk"
cp "$REPO_ROOT/tools/check_spark_mode_ratchet.sh" "$REPO/tools/check_spark_mode_ratchet.sh"
cp "$REPO_ROOT/tools/format_selection.sh" "$REPO/tools/format_selection.sh"
cp "$REPO_ROOT/tools/ci/check_dco.sh" "$REPO/tools/ci/check_dco.sh"
commit
set +e
# MAKELEVEL and MAKEFLAGS are unset: this run is a top-level one, not a sub-make of the test
# target (a sub-make prints "Entering directory").
make_out="$(cd "$REPO" && env -u MAKELEVEL -u MAKEFLAGS -u MFLAGS \
   make -f "$REPO_ROOT/Makefile" pre-review BASE=main PRE_REVIEW_SELFTESTS= 2>&1)"
make_rc=$?
set -e
if [[ "$make_rc" -eq 0 ]] \
   && [[ "$(head -n 1 <<<"$make_out")" == "PRE-REVIEW TREE PASS — working tree clean" ]] \
   && ! grep -qE '^(PRE_REVIEW_MAKE=|bash tools/)' <<<"$make_out"; then
   echo "ok    make pre-review: gate lines only, recipe not echoed (RC 0)"
else
   echo "FAIL  make pre-review: RC $make_rc, recipe echoed or first line wrong; output:"
   while IFS= read -r out_line; do echo "      $out_line"; done <<<"$make_out"
   failures=$((failures + 1))
fi

# A failing self-test of the gate stops `make pre-review`: its prerequisite fails and
# pre_review.sh does not run (no PRE-REVIEW line). A fixture target stands in for the self-test.
new_repo
mkdir -p "$REPO/tools/ci"
cp "$GATE" "$REPO/tools/pre_review.sh"
cp "$REPO_ROOT/Makefile" "$REPO/Makefile"
printf 'fixture-selftest-fail:\n\t@false\n' >>"$REPO/Makefile"
commit
set +e
fail_out="$(cd "$REPO" && env -u MAKELEVEL -u MAKEFLAGS -u MFLAGS \
   make pre-review BASE=main PRE_REVIEW_SELFTESTS=fixture-selftest-fail 2>&1)"
fail_rc=$?
set -e
if [[ "$fail_rc" -ne 0 ]] && ! grep -q 'PRE-REVIEW' <<<"$fail_out" \
   && grep -q 'fixture-selftest-fail' <<<"$fail_out"; then
    echo "ok    make pre-review: a failing self-test stops the gate (RC $fail_rc)"
else
    echo "FAIL  make pre-review: failing self-test did not stop the gate (RC $fail_rc); output:"
    while IFS= read -r out_line; do echo "      $out_line"; done <<<"$fail_out"
    failures=$((failures + 1))
fi

# PRE_REVIEW_SELFTESTS is reserved for this fixture: an inherited (even empty) value from the
# environment must not skip the self-tests; only an explicit command-line assignment does.
# `make -n` lists the recipes: the self-test targets appear (environment) or not (command line).
set +e
env_out="$(cd "$REPO_ROOT" && env -u MAKELEVEL -u MAKEFLAGS -u MFLAGS PRE_REVIEW_SELFTESTS= \
   make -n pre-review BASE=main 2>&1)"
cli_out="$(cd "$REPO_ROOT" && env -u MAKELEVEL -u MAKEFLAGS -u MFLAGS \
   make -n pre-review BASE=main PRE_REVIEW_SELFTESTS= 2>&1)"
set -e
if grep -q 'tools/test_ci_plan.sh' <<<"$env_out" && grep -q 'tools/test_run_local_stage.sh' <<<"$env_out" \
   && ! grep -q 'tools/test_ci_plan.sh' <<<"$cli_out"; then
    echo "ok    make pre-review: self-tests: environment value ignored, command line skips them"
else
    echo "FAIL  make pre-review: PRE_REVIEW_SELFTESTS precedence (environment must not skip them)"
    failures=$((failures + 1))
fi

if [[ $failures -ne 0 ]]; then
   echo "test_pre_review: $failures of $case_no case(s) failed" >&2
   exit 1
fi
echo "test_pre_review: all $case_no cases passed"
