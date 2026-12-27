#!/usr/bin/env bash
# test_spark_mode_ratchet.sh
#
# Self-test of tools/check_spark_mode_ratchet.sh. Each case builds a throw-away git repository under a
# temporary directory (the repository of this checkout is never read or written), commits a base on main
# with a feature branch on top, runs the ratchet against main and checks the output lines and the exit
# status. The list tools/spark_mode_baseline.txt is read as the blob of the scanned revision (HEAD by
# default), so the cases below also check that an uncommitted change of the list has no effect.
#
# Usage: tools/test_spark_mode_ratchet.sh
# Exit:  0 when every case passes; 1 otherwise.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RATCHET="$REPO_ROOT/tools/check_spark_mode_ratchet.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

case_no=0
failures=0
REPO=""
OUT=""
RC=0

# new_repo: a repository on main with demo.ads (explicit mode), demo.adb (no mode, listed), the list, and a
# feature branch checked out at the same commit.
new_repo() {
   case_no=$((case_no + 1))
   REPO="$WORK/case-$case_no"
   mkdir -p "$REPO/libs/demo/src" "$REPO/tools"
   git -C "$REPO" init -q -b main
   git -C "$REPO" config user.name "Ratchet Test"
   git -C "$REPO" config user.email "ratchet-test@example.invalid"
   git -C "$REPO" config commit.gpgsign false
   printf 'package Demo with SPARK_Mode => On is\nend Demo;\n' > "$REPO/libs/demo/src/demo.ads"
   printf 'package body Demo is\nend Demo;\n' > "$REPO/libs/demo/src/demo.adb"
   printf '# fixture list\nlibs/demo/src/demo.adb\n' > "$REPO/tools/spark_mode_baseline.txt"
   git -C "$REPO" add -A
   git -C "$REPO" commit -q -s -m "chore: base"
   git -C "$REPO" checkout -q -b feature
}

# put <path> <text>: write a file of the fixture (text as given, with a final newline).
put() {
   printf '%s\n' "$2" > "$REPO/$1"
}

# commit_all <message>: commit the whole working tree on the current branch (empty commits allowed).
commit_all() {
   git -C "$REPO" add -A
   git -C "$REPO" commit -q --allow-empty -s -m "$1"
}

# run_ratchet [args]: run the real ratchet in $REPO; sets OUT and RC.
run_ratchet() {
   set +e
   OUT="$(cd "$REPO" && bash "$RATCHET" "$@" 2>&1)"
   RC=$?
   set -e
}

# expect <case name> <want RC> <pattern>...: RC must match and every ERE pattern must match one output line.
expect() {
   local name="$1" want_rc="$2" ok=1 pat
   shift 2
   if [[ "$RC" -ne "$want_rc" ]]; then ok=0; fi
   for pat in "$@"; do
      if ! grep -qE -- "$pat" <<<"$OUT"; then ok=0; fi
   done
   if [[ $ok -eq 1 ]]; then
      echo "ok    $name (RC $RC)"
   else
      echo "FAIL  $name: RC $RC, expected RC $want_rc and lines matching: $*"
      while IFS= read -r out_line; do echo "      $out_line"; done <<<"$OUT"
      failures=$((failures + 1))
   fi
}

# A summary line for the demo fixture: N omissions, M listed, K FIXED, F failing.
summary() {
   echo "^SPARK-MODE summary: $1 omissions, $2 listed, $3 FIXED, $4 failing: $5\$"
}

# 1. A listed unit without a mode is LISTED; the gate passes.
new_repo
commit_all "test: no change"
run_ratchet --base main
expect "listed body without mode: LISTED, PASS" 0 \
   '^SPARK-MODE LISTED libs/demo/src/demo.adb: package body, line 1' \
   "$(summary 1 1 0 0 PASS)"

# 2. A new unit without a mode is NEW (not in the list).
new_repo
put libs/demo/src/new.adb 'package body New is
end New;'
commit_all "feat(demo): add a body without a mode"
run_ratchet --base main
expect "new unit without mode: NEW, FAIL" 1 \
   '^SPARK-MODE NEW libs/demo/src/new.adb: package body, line 1, no SPARK_Mode at unit level;' \
      'not in tools/spark_mode_baseline.txt$' \
   "$(summary 2 1 0 1 FAIL)"

# 3. A library instantiation with a configuration pragma SPARK_Mode before it states its mode.
new_repo
put libs/demo/src/inst.ads 'pragma SPARK_Mode (On);
package Inst is new Gen;'
commit_all "feat(demo): add an instantiation with a configuration pragma"
run_ratchet --base main
expect "instantiation with configuration pragma: not an omission, PASS" 0 \
   "$(summary 1 1 0 0 PASS)"

# 4. A sub-declaration that states SPARK_Mode does not give the unit its mode: NEW.
new_repo
put libs/demo/src/sub.ads 'package Sub is
   procedure Q with SPARK_Mode => On;
end Sub;'
commit_all "feat(demo): add a spec whose only mode is on a subprogram"
run_ratchet --base main
expect "sub-declaration mode is not the unit mode: NEW, FAIL" 1 \
   '^SPARK-MODE NEW libs/demo/src/sub.ads: package spec, line 1, no SPARK_Mode at unit level' \
   "$(summary 2 1 0 1 FAIL)"

# 5. A unit whose mode the reader does not determine is UNDET (a renaming), never guessed.
new_repo
put libs/demo/src/ren.ads 'package Ren renames Demo;'
commit_all "feat(demo): add a renaming"
run_ratchet --base main
expect "renaming: UNDET, FAIL" 1 \
   '^SPARK-MODE UNDET libs/demo/src/ren.ads: line 1: renaming$' \
   "$(summary 1 1 0 1 FAIL)"

# 6. A binary file is UNDET (the reader does not read it).
new_repo
printf 'package body B is\n\000\nend B;\n' > "$REPO/libs/demo/src/bin.adb"
commit_all "feat(demo): add a binary body"
run_ratchet --base main
expect "binary file: UNDET, FAIL" 1 \
   '^SPARK-MODE UNDET libs/demo/src/bin.adb: binary file$'

# 7. A listed unit that gains a mode (a section pragma) is FIXED; the gate still passes.
new_repo
put libs/demo/src/demo.adb 'package body Demo is
   pragma SPARK_Mode (On);
end Demo;'
commit_all "feat(demo): state the mode of the body"
run_ratchet --base main
expect "listed unit gains a mode: FIXED, PASS" 0 \
   '^SPARK-MODE FIXED libs/demo/src/demo.adb: now states SPARK_Mode on ' \
   "$(summary 0 1 1 0 PASS)"

# 8. A listed path that no longer exists is FIXED; the gate still passes.
new_repo
git -C "$REPO" rm -q libs/demo/src/demo.adb
commit_all "refactor(demo): remove the body"
run_ratchet --base main
expect "listed path removed: FIXED, PASS" 0 \
   '^SPARK-MODE FIXED libs/demo/src/demo.adb: no longer in HEAD$' \
   "$(summary 0 1 1 0 PASS)"

# 9. Reintroduction: a unit that states its mode on main and loses it while listed is REINTRODUCED.
new_repo
git -C "$REPO" checkout -q main
put libs/demo/src/demo.adb 'package body Demo is
   pragma SPARK_Mode (On);
end Demo;'
git -C "$REPO" add -A
git -C "$REPO" commit -q -s -m "feat(demo): state the mode of the body on main"
git -C "$REPO" checkout -q -B feature main
put libs/demo/src/demo.adb 'package body Demo is
end Demo;'
commit_all "refactor(demo): drop the mode of the body"
run_ratchet --base main
expect "mode lost on the branch while listed: REINTRODUCED, FAIL" 1 \
   '^SPARK-MODE REINTRODUCED libs/demo/src/demo.adb: no SPARK_Mode on HEAD but SPARK_Mode on ' \
   "$(summary 1 1 0 1 FAIL)"

# 10. An entry added to the list for a unit absent on main is ADDED (the list is not extended).
new_repo
put libs/demo/src/ghost.adb 'package body Ghost is
end Ghost;'
printf '# fixture list\nlibs/demo/src/demo.adb\nlibs/demo/src/ghost.adb\n' > "$REPO/tools/spark_mode_baseline.txt"
commit_all "chore(demo): list a new unit"
run_ratchet --base main
expect "list extended with an absent unit: ADDED, FAIL" 1 \
   '^SPARK-MODE ADDED libs/demo/src/ghost.adb: listed, but absent on main$'

# 11. An unsorted list is a BASELINE FAIL.
new_repo
printf '# fixture list\nlibs/demo/src/demo.ads\nlibs/demo/src/demo.adb\n' > "$REPO/tools/spark_mode_baseline.txt"
commit_all "chore(demo): unsorted list"
run_ratchet --base main
expect "unsorted list: BASELINE, FAIL" 1 \
   '^SPARK-MODE BASELINE tools/spark_mode_baseline.txt:3: not sorted \(after libs/demo/src/demo.ads\):' \
      'libs/demo/src/demo.adb$'

# 12. A duplicate entry is a BASELINE FAIL.
new_repo
printf '# fixture list\nlibs/demo/src/demo.adb\nlibs/demo/src/demo.adb\n' > "$REPO/tools/spark_mode_baseline.txt"
commit_all "chore(demo): duplicate entry"
run_ratchet --base main
expect "duplicate entry: BASELINE, FAIL" 1 \
   '^SPARK-MODE BASELINE tools/spark_mode_baseline.txt:3: duplicate entry: libs/demo/src/demo.adb$'

# 13. A list absent at the scanned revision (HEAD) is a repository error (exit 2), never a pass.
new_repo
rm -f "$REPO/tools/spark_mode_baseline.txt"
commit_all "chore(demo): drop the list"
run_ratchet --base main
expect "list absent at HEAD: exit 2" 2 \
   '^check_spark_mode_ratchet: cannot read tools/spark_mode_baseline.txt at HEAD$'

# 14. An unknown base is a usage error (exit 2).
new_repo
commit_all "test: no change"
run_ratchet --base no-such-ref
expect "unknown base: exit 2" 2 \
   "^check_spark_mode_ratchet: 'no-such-ref' is not a commit$"

# 15. An uncommitted change of the list has no effect: the list is read at HEAD, so demo.adb stays listed
# (an emptied working-tree list would make it NEW).
new_repo
commit_all "test: no change"
printf '# fixture list, emptied in the working tree only\n' > "$REPO/tools/spark_mode_baseline.txt"
run_ratchet --base main
expect "uncommitted list change ignored: LISTED, PASS" 0 \
   '^SPARK-MODE LISTED libs/demo/src/demo.adb: package body, line 1' \
   "$(summary 1 1 0 0 PASS)"

# 16. A list absent at the scanned revision (--rev main, where it was never committed) is exit 2; the
# message names that revision.
new_repo
git -C "$REPO" checkout -q main
git -C "$REPO" rm -q tools/spark_mode_baseline.txt
git -C "$REPO" commit -q -s -m "chore(demo): drop the list on main"
git -C "$REPO" checkout -q feature
run_ratchet --base main --rev main
expect "list absent at --rev main: exit 2" 2 \
   '^check_spark_mode_ratchet: cannot read tools/spark_mode_baseline.txt at main$'

if [[ $failures -ne 0 ]]; then
   echo "test_spark_mode_ratchet: $failures of $case_no case(s) failed" >&2
   exit 1
fi
echo "test_spark_mode_ratchet: all $case_no cases passed"
