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
   git -C "$REPO" add -A
   git -C "$REPO" commit -q -s -m "chore: base"
   git -C "$REPO" checkout -q -b feature
}

# commit [message]: commit the working tree on the feature branch, DCO signed.
commit() {
   git -C "$REPO" add -A
   git -C "$REPO" commit -q --allow-empty -s -m "${1:-feat(demo): change}"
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

# expect <case name> <want RC, or -> <exact output line>
expect() {
   local name="$1" want_rc="$2" want_line="$3" ok=1
   if [[ "$want_rc" != "-" && "$RC" -ne "$want_rc" ]]; then ok=0; fi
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
   "PRE-REVIEW COMMITS FAIL — no matching Signed-off-by (author name and address): $short7 feat(demo): change Pre Review Test <pre-review-test@example.invalid>"

new_repo
commit_with_message "feat(demo): change

Signed-off-by: Someone Else <other@example.org>"
short7="$(git -C "$REPO" log -1 --format=%h HEAD)"
run_gate
expect "COMMITS FAIL: Signed-off-by names another signer" 1 \
   "PRE-REVIEW COMMITS FAIL — no matching Signed-off-by (author name and address): $short7 feat(demo): change Pre Review Test <pre-review-test@example.invalid>"

new_repo
commit "feat(demo)!: drop the old api"
short="$(git -C "$REPO" rev-parse --short=8 HEAD)"
run_gate
expect "COMMITS FAIL: breaking marker in subject" 1 \
   "PRE-REVIEW COMMITS FAIL — 1 of 1 commit(s) rejected: $short: breaking marker '!' in subject"

# commit_with_trailer <co-author line>: a signed commit whose body carries the trailer.
commit_with_trailer() {
   local msg="$WORK/commit-message-$case_no"
   printf 'feat(demo): add the demo body\n\nSigned-off-by: Pre Review Test <pre-review-test@example.invalid>\n%s\n' "$1" > "$msg"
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
commit
run_gate
expect "MASKING PASS: a comment naming Assume is not a construct" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' "$DEMO_ASSUME" > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: pragma Assume located" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Assume (Count > 0);"

new_repo
printf '%s\n' "$DEMO_ASSUME" > "$REPO/libs/demo/src/demo.adb"
commit
ALLOW="MASKING"
run_gate
expect "MASKING PASS: waived by PRE_REVIEW_ALLOW, location still listed" - \
   "PRE-REVIEW MASKING PASS — waived by PRE_REVIEW_ALLOW (MASKING): 1 location(s): libs/demo/src/demo.adb:4: pragma Assume (Count > 0);"

new_repo
printf '{"x": 1}\n' > "$REPO/tools/coverage_baseline.json"
commit
run_gate
expect "MASKING FAIL: coverage baseline changed" 1 \
   "PRE-REVIEW MASKING FAIL — 1 baseline file(s) changed: tools/coverage_baseline.json"

new_repo
mkdir -p "$REPO/spikes/demo/src"
printf '%s\n' "$DEMO_ASSUME" > "$REPO/spikes/demo/src/demo.adb"
commit
run_gate
expect "MASKING PASS: spikes/ is outside the Ada scope" 0 \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check is' '   begin' \
   '      pragma Annotate (GNATprove,' '                       False_Positive, "reason");' \
   '      null;' '   end Check;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: GNATprove annotation split over two lines" - \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Annotate (GNATprove, False_Positive, "reason");'

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check (Count : Integer)' '     with SPARK_Mode =>' \
   '       Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: SPARK_Mode => Off split over two lines" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:3: with SPARK_Mode => Off;"

new_repo
printf '%s\n' 'package body Demo is' '   procedure Check is' '   begin' \
   '      pragma Annotate' '        (Xcov, Exempt_On, "reason");' \
   '      null;' '   end Check;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: gnatcov exemption split over two lines" - \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:4: pragma Annotate (Xcov, Exempt_On, "reason");'

# Aspect forms on a declaration header (single line, ending in ';' or 'is'), and multi-line aspects.
new_repo
printf '%s\n' 'package Demo is' '   procedure P with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit
run_gate
expect "MASKING FAIL: procedure P with SPARK_Mode => Off;" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:2: procedure P with SPARK_Mode => Off;"

new_repo
printf '%s\n' 'package body Demo with SPARK_Mode => Off is' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: package body X with SPARK_Mode => Off is" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:1: package body Demo with SPARK_Mode => Off is"

new_repo
printf '%s\n' 'package body Demo is' '   function F return Integer with SPARK_Mode => Off is' '   begin' '      return 1;' \
   '   end F;' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: function F return T with SPARK_Mode => Off is" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: function F return Integer with SPARK_Mode => Off is"

new_repo
printf '%s\n' 'package Demo is' '   procedure P' '     with' '       SPARK_Mode =>' '         Off,' \
   '       Pre => True;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit
run_gate
expect "MASKING FAIL: aspect split over several lines on a header" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:4: SPARK_Mode => Off, Pre => True;"

new_repo
printf '%s\n' 'package Demo is' '   procedure P' '     with Annotate => (GNATprove, Intentional, "reason");' 'end Demo;' \
   > "$REPO/libs/demo/src/demo.ads"
commit
run_gate
expect "MASKING FAIL: Annotate aspect on a header" - \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:3: with Annotate => (GNATprove, Intentional, "reason");'

new_repo
printf '%s\n' 'package body Demo is' '   -- pragma Assume (Count > 0);' '   -- procedure P with SPARK_Mode => Off;' 'end Demo;' \
   > "$REPO/libs/demo/src/demo.adb"
commit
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
commit
run_gate
expect "MASKING PASS: pre-existing masking, only another subprogram changed" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# String and character literals: a '--' or a pragma name inside one is not code.
new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "--"; pragma Assume (True);' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: pragma Assume after a string holding --" - \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: S : constant String := "--"; pragma Assume (True);'

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "pragma Assume (True);";' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING PASS: masking text inside a string literal" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "say ""pragma Assume (True);"" -- x";' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING PASS: string with escaped quotes around masking text" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package body Demo is' '   S : constant String := "a""b"; pragma Assume (True);' 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: pragma Assume after a string with an escaped quote" - \
   'PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: S : constant String := "a""b"; pragma Assume (True);'

new_repo
printf '%s\n' 'package body Demo is' "   C : constant Character := '\"'; pragma Assume (True);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: pragma Assume after the character literal '\"'" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: C : constant Character := '\"'; pragma Assume (True);"

new_repo
printf '%s\n' 'package body Demo is' "   C : constant Character := '-'; pragma Assume (True);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: pragma Assume after the character literal '-'" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: C : constant Character := '-'; pragma Assume (True);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (X'First > 0);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: attribute tick X'First is not a literal" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (X'First > 0);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (T'(1) = 1);" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: qualified expression T'(1) is not a literal" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (T'(1) = 1);"

new_repo
printf '%s\n' 'package body Demo is' "   pragma Assume (T'('a') = 'a');" 'end Demo;' > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING FAIL: qualified character literal T'('a')" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.adb:2: pragma Assume (T'('a') = 'a');"

# Pre-existing masking in a statement that gains an unrelated line: a note, not a failure.
new_repo
git -C "$REPO" checkout -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer)' '     with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
git -C "$REPO" commit -q -a -s -m "chore: pre-existing masking"
git -C "$REPO" checkout -q feature
git -C "$REPO" rebase -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' '     with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit
run_gate
expect "MASKING NEEDS-EVIDENCE: pre-existing masking, parameter added" - \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:4 pre-existing masking in a modified statement"
expect "MASKING PASS summary beside the note" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
git -C "$REPO" checkout -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer)' '     with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
git -C "$REPO" commit -q -a -s -m "chore: pre-existing masking"
git -C "$REPO" checkout -q feature
git -C "$REPO" rebase -q main
printf '%s\n' 'package Demo is' '   procedure P (A : Integer;' '                B : Integer)' '     with SPARK_Mode => Off;' \
   '   procedure Q with SPARK_Mode => Off;' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
commit
run_gate
expect "MASKING FAIL wins when an added construct and a note coexist" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/demo.ads:5: procedure Q with SPARK_Mode => Off;"
expect "MASKING note still listed beside the FAIL" - \
   "PRE-REVIEW MASKING NEEDS-EVIDENCE — libs/demo/src/demo.ads:4 pre-existing masking in a modified statement"

# --- MASKING: SPARK_Mode of an added unit ------------------------------------
# An added unit under libs/*/src needs an effective SPARK_Mode at HEAD (no FAIL for On or Off; Off is
# then the masking regex's business). The RC is not checked: the TESTS check fails these fixtures.

new_repo
printf '%s\n' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING FAIL: added spec without SPARK_Mode" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit has no SPARK_Mode"

new_repo
printf '%s\n' 'package Extra' '  with SPARK_Mode =>' '    On' 'is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING PASS: aspect SPARK_Mode => On over several lines" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Extra is' '   pragma SPARK_Mode (On);' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING PASS: pragma SPARK_Mode (On) first in the visible part" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'pragma SPARK_Mode (On);' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING PASS: configuration-style pragma before the unit" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

# The body does not inherit the mode of its spec (SPARK User's Guide: Auto for a body with no mode).
new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
printf '%s\n' 'package body Extra is' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit
run_gate
expect "MASKING FAIL: added body without SPARK_Mode, spec On (no inheritance)" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.adb:1 unit has no SPARK_Mode"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
printf '%s\n' 'package body Extra with SPARK_Mode => On is' 'end Extra;' > "$REPO/libs/demo/src/extra.adb"
commit
run_gate
expect "MASKING PASS: body states its own SPARK_Mode => On" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Extra is' '   -- SPARK_Mode => On' '   S : constant String := "SPARK_Mode => On";' 'end Extra;' \
   > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING FAIL: SPARK_Mode only in a comment or a string" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit has no SPARK_Mode"

new_repo
printf '%s\n' 'package Extra is' '   procedure P with SPARK_Mode => On;' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING FAIL: SPARK_Mode only on a nested declaration" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 unit has no SPARK_Mode"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => Off is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING FAIL: added Off without waiver" - \
   "PRE-REVIEW MASKING FAIL — 1 location(s): libs/demo/src/extra.ads:1: package Extra with SPARK_Mode => Off is"

new_repo
printf '%s\n' 'package Extra with SPARK_Mode => Off is' 'end Extra;' > "$REPO/libs/demo/src/extra.ads"
commit
ALLOW="MASKING"
run_gate
waived_line="PRE-REVIEW MASKING PASS — waived by PRE_REVIEW_ALLOW (MASKING): 1 location(s): "
waived_line+="libs/demo/src/extra.ads:1: package Extra with SPARK_Mode => Off is"
expect "MASKING waived: added Off with PRE_REVIEW_ALLOW=MASKING" - "$waived_line"

# A child spec with no mode takes its parent's visible mode; a private child, its parent's private part
# or else the parent's visible mode.
new_repo
printf '%s\n' 'package Demo with SPARK_Mode => On is' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
printf '%s\n' 'package Demo.Kid is' 'end Demo.Kid;' > "$REPO/libs/demo/src/demo-kid.ads"
commit
run_gate
expect "MASKING PASS: public child without mode inherits On from its parent" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Demo with SPARK_Mode => On is' 'end Demo;' > "$REPO/libs/demo/src/demo.ads"
printf '%s\n' 'private package Demo.Priv is' 'end Demo.Priv;' > "$REPO/libs/demo/src/demo-priv.ads"
commit
run_gate
expect "MASKING PASS: private child without mode inherits the parent visible On" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' 'package Demo.Kid is' 'end Demo.Kid;' > "$REPO/libs/demo/src/demo-kid.ads"
commit
run_gate
expect "MASKING FAIL: child of a parent without mode" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/demo-kid.ads:1 unit has no SPARK_Mode"

# Files outside the analysed scope, and an old file that is only modified.
new_repo
printf '%s\n' 'package Extra is' 'end Extra;' > "$REPO/libs/demo/tests/src/extra.ads"
mkdir -p "$REPO/libs/demo/examples"
printf '%s\n' 'procedure Extra is' 'begin' '   null;' 'end Extra;' > "$REPO/libs/demo/examples/extra.adb"
commit
run_gate
expect "MASKING PASS: added units under tests/ and examples/ are out of scope" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf '%s\n' "$DEMO_CODE" > "$REPO/libs/demo/src/demo.adb"
commit
run_gate
expect "MASKING PASS: old body without mode, only modified" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf 'package Extra with SPARK_Mode => On is\r\nend Extra;\r\n' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING PASS: CRLF line endings do not hide the SPARK_Mode" - \
   "PRE-REVIEW MASKING PASS — no masking construct in added Ada lines; no baseline changed"

new_repo
printf 'package Extra is\000\nend Extra;\n' > "$REPO/libs/demo/src/extra.ads"
commit
run_gate
expect "MASKING FAIL: binary unit is reported, not skipped" - \
   "PRE-REVIEW MASKING FAIL — libs/demo/src/extra.ads:1 binary file, SPARK_Mode not read"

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
   "PRE-REVIEW TESTS FAIL — 1 added test procedure(s) without --@covers: libs/demo/tests/src/demo_tests.adb:2 Test_Demo"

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
   "PRE-REVIEW FORMAT FAIL — not gnatformat-clean: libs/demo/src/demo.adb is not correctly formatted; libs/demo/tests/src/demo_tests.adb is not correctly formatted (run gmake format)"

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
# is the gate's lines only, the recipe is not echoed.
new_repo
mkdir -p "$REPO/tools/ci"
cp "$GATE" "$REPO/tools/pre_review.sh"
cp "$REPO_ROOT/tools/format_selection.sh" "$REPO/tools/format_selection.sh"
cp "$REPO_ROOT/tools/ci/check_dco.sh" "$REPO/tools/ci/check_dco.sh"
commit
set +e
# MAKELEVEL and MAKEFLAGS are unset: this run is a top-level one, not a sub-make of the test
# target (a sub-make prints "Entering directory").
make_out="$(cd "$REPO" && env -u MAKELEVEL -u MAKEFLAGS -u MFLAGS make -f "$REPO_ROOT/Makefile" pre-review BASE=main 2>&1)"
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

if [[ $failures -ne 0 ]]; then
   echo "test_pre_review: $failures of $case_no case(s) failed" >&2
   exit 1
fi
echo "test_pre_review: all $case_no cases passed"
