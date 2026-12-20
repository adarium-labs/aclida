#!/usr/bin/env bash
# test_prove_cold.sh - self-test of tools/prove_cold.sh on a fixture worktree (no Ada, no network).
#
# The fixture worktree holds the real prove_cold.sh and prove_lib.sh, a fake tools/prove.sh (cold-start
# checks, a fresh capture, exit status from FAKE_EXIT), and a state dir named after the slug, standing
# for REMOTE_GATE_STATE. PATH shims for mv and rm fail on demand (while $T/mv.fail or $T/rm.fail
# exists), and a date shim sets the archive clock back. Every deletion is inside $T; sentinels outside
# proof-archive and in another slug's state dir are checked intact.
#
# PROVE_COLD_MOUNTINFO is a test-only hook: the mount table prove_cold reads (Linux mountinfo format).
#
# Usage: tools/test_prove_cold.sh        (also: gmake test-prove-cold)
set -euo pipefail
# The cases set the proof settings they need: an operator's values must not leak into them.
unset PROOF_CACHE PROOF_CACHE_DIR REMOTE_GATE_PROOF_ARCHIVES_KEEP PROVE_COLD_MOUNTINFO FAKE_EXIT

HERE=$(cd "$(dirname "$0")" && pwd -P)
T=$(mktemp -d "${TMPDIR:-/tmp}/prove-cold-test.XXXXXX")
trap 'rm -rf "$T"' EXIT
REAL_MV=$(command -v mv)
REAL_RM=$(command -v rm)
REAL_DATE=$(command -v date)
CRATES="common style reflow layout aclida_terminal cli docgen"
SLUG_T=aclida-test
STATE_T=$T/gate/$SLUG_T
OTHER_T=$T/gate/other-slug
FAILS=0
CASES=0

check() { # name command...
   local name=$1
   shift
   CASES=$((CASES + 1))
   if "$@"; then
      echo "ok - $name"
   else
      echo "not ok - $name"
      FAILS=$((FAILS + 1))
   fi
}

# PATH shims: mv and rm fail on demand; the rest is the real command.
mkdir -p "$T/shim"
cat >"$T/shim/mv" <<EOF
#!/usr/bin/env bash
if [ -e "$T/mv.fail" ]; then echo "mv: shim refusal" >&2; exit 1; fi
exec "$REAL_MV" "\$@"
EOF
cat >"$T/shim/rm" <<EOF
#!/usr/bin/env bash
if [ -e "$T/rm.fail" ] && [ "\${1:-}" != --version ]; then echo "rm: shim refusal" >&2; exit 1; fi
exec "$REAL_RM" "\$@"
EOF
# date shim: the archive clock, set back to 2026-01-01; other calls are the real date.
mkdir -p "$T/datebin"
cat >"$T/datebin/date" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do case "\$a" in +%Y*) echo 20260101T000000Z; exit 0 ;; esac; done
exec "$REAL_DATE" "\$@"
EOF
chmod +x "$T/shim/mv" "$T/shim/rm" "$T/datebin/date"

export FAKE_COUNT=$T/fake.count FAKE_LOG=$T/fake.log

# The fake prover: the cold-start checks, a launch log line, a fresh capture under its cache root.
write_fake_prover() {
   cat >"$WT/tools/prove.sh" <<'EOF'
#!/usr/bin/env bash
# fake prover (test fixture): checks the cold start, logs the launch, publishes a fresh capture
set -u
count=$(( $(cat "$FAKE_COUNT" 2>/dev/null || echo 0) + 1 ))
echo "$count" >"$FAKE_COUNT"
bad=""
root=${PROOF_CACHE_DIR:-.proof-cache}
[ "${PROOF_CACHE:-}" = off ] || bad="$bad cache-on"
[ -d "$root" ] || bad="$bad no-cache-root"
[ ! -e "$root/sentinel" ] || bad="$bad cache-sentinel"
for c in common style reflow layout aclida_terminal cli docgen; do
   [ ! -e "libs/$c/obj/gnatprove" ] || bad="$bad obj-$c"
done
echo "launch $count root=$root args=$* bad=${bad:-none}" >>"$FAKE_LOG"
[ -z "$bad" ] || exit 4
mkdir -p "$root/fake-token/cli"
echo "capture $count" >"$root/fake-token/cli/last-run.txt"
exit "${FAKE_EXIT:-0}"
EOF
   chmod +x "$WT/tools/prove.sh"
}

# A fresh fixture worktree with stale state: a VC cache sentinel and one sentinel per crate. Another
# slug's state dir and a bystander tree outside the worktree are planted to be checked intact.
new_worktree() {
   rm -rf "$T/wt" "$T/gate" "$T/outside" "$T/shared" "$T/fake.count" "$T/fake.log" "$T/mv.fail" \
      "$T/rm.fail" "$T/trash.log" "$T/trashed" "$T/mountinfo"
   WT=$T/wt
   mkdir -p "$WT/tools" "$STATE_T" "$T/outside" "$T/shared/.proof-cache"
   cp "$HERE/prove_cold.sh" "$HERE/prove_lib.sh" "$WT/tools/"
   write_fake_prover
   mkdir -p "$WT/.proof-cache"
   echo stale >"$WT/.proof-cache/sentinel"
   local c
   for c in $CRATES; do
      mkdir -p "$WT/libs/$c/obj/gnatprove"
      echo "stale $c" >"$WT/libs/$c/obj/gnatprove/sentinel"
   done
   echo shared >"$T/shared/.proof-cache/vc"
   echo keep >"$T/outside/keep"
   mkdir -p "$OTHER_T/proof-archive/20260101T000000Z"
   echo other >"$OTHER_T/proof-archive/20260101T000000Z/keep"
   WTP=$(cd "$WT" && pwd -P)
   : >"$T/fake.log"
}

# cold ARGS...: runs the wrapper in the fixture worktree; sets RC, OUT (stdout) and ERR (stderr).
# COLD_PATH (PATH of the run), SLUG_ARG (REMOTE_GATE_SLUG, default the test slug) and STATE_ARG
# (REMOTE_GATE_STATE, default the test state dir) may be set by the caller.
cold() {
   set +e
   OUT=$(cd "$WT" && PATH="${COLD_PATH:-$T/shim:$PATH}" REMOTE_GATE_STATE="${STATE_ARG:-$STATE_T}" \
      REMOTE_GATE_SLUG="${SLUG_ARG-$SLUG_T}" bash "$WT/tools/prove_cold.sh" "$@" \
      2>"$T/err")
   RC=$?
   ERR=$(cat "$T/err")
   set -e
}

# cold_with PATH ARGS...: the cold run with the given PATH
cold_with() {
   local p=$1
   shift
   COLD_PATH=$p cold "$@"
}

archives() { find "$STATE_T/proof-archive" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' 2>/dev/null | wc -l; }
archived() { awk -F'\t' -v s="$1" '$1 == s { print $2 }' "$ARCHIVE/moves.txt"; }
launches() { cat "$T/fake.count" 2>/dev/null || echo 0; }
devino() { stat -c '%d %i' -- "$1"; }
# Conjunctions for check (a shell && would end the check command itself).
gone() { local p; for p in "$@"; do [ ! -e "$p" ] && [ ! -L "$p" ] || return 1; done; }
r0_kept() { [ "$(archives)" -eq 1 ] && [ ! -e "$T/fake.count" ] && [ -f "$WT/.proof-cache/sentinel" ]; }

# seed NAME [complete]: an archive of an earlier run, well formed: moves.txt exact, one destination
seed() {
   local name=$1 dir=$STATE_T/proof-archive/$1
   mkdir -p "$dir/01-old"
   echo "old $name" >"$dir/01-old/sentinel"
   printf '%s\t%s\n' "$T/old-src/$name" "$dir/01-old" >"$dir/moves.txt"
   if [ "${2:-}" = complete ]; then : >"$dir/complete"; fi
   return 0
}

# ---------------------------------------------------------------------------
# T-a: cold start. Sentinels are moved (not copied) into one archive, the prover sees a cold tree,
# the capture it writes is the new one, and a second launch gets its own archive.
# ---------------------------------------------------------------------------
new_worktree
cold -- -k
check "T-a: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "T-a: the prover was launched once" [ "$(launches)" -eq 1 ]
check "T-a: the prover saw a cold start (no sentinel, no obj/gnatprove, PROOF_CACHE=off)" \
   grep -q ' bad=none$' "$T/fake.log"
check "T-a: the prover got the worktree cache root and the step arguments" \
   grep -q "^launch 1 root=$WTP/.proof-cache args=-- -k " "$T/fake.log"
check "T-a: one archive directory" [ "$(archives)" -eq 1 ]
ARCHIVE=$(find "$STATE_T/proof-archive" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' | head -1)
check "T-a: moves.txt lists 8 moves (cache root and 7 crates)" [ "$(wc -l <"$ARCHIVE/moves.txt")" -eq 8 ]
check "T-a: end marker written after the moves" [ -f "$ARCHIVE/complete" ]
check "T-a: VC cache sentinel archived" [ -f "$(archived "$WTP/.proof-cache")/sentinel" ]
check "T-a: cli result tree archived" [ -f "$(archived "$WTP/libs/cli/obj/gnatprove")/sentinel" ]
check "T-a: worktree result tree gone (moved, not copied)" [ ! -e "$WT/libs/cli/obj/gnatprove" ]
check "T-a: new capture published under the worktree cache root" \
   grep -qx 'capture 1' "$WT/.proof-cache/fake-token/cli/last-run.txt"
check "T-a: moves are echoed on stdout" grep -q 'prove_cold: moved .proof-cache' <<<"$OUT"
check "T-a: shared-clone bystander untouched" [ -f "$T/shared/.proof-cache/vc" ]
check "T-a: nothing deleted outside the worktree" [ -f "$T/outside/keep" ]

echo stale >"$WT/.proof-cache/sentinel"
cold -- -k
check "T-a2: second launch exits 0" [ "$RC" -eq 0 ]
check "T-a2: second launch gets its own archive" [ "$(archives)" -eq 2 ]
check "T-a2: second launch is cold too" [ "$(grep -c ' bad=none$' "$T/fake.log")" -eq 2 ]

# ---------------------------------------------------------------------------
# T-c: a failing mv stops the step before the prover starts (exit 1, message, nothing moved)
# and no end marker is written, so the older archives are not purged.
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z complete
seed 20260102T000000Z
seed 20260103T000000Z
: >"$T/mv.fail"
cold -- -k
check "T-c: failing mv: exit 1" [ "$RC" -eq 1 ]
check "T-c: failing mv: message names the source" grep -q "prove_cold: mv failed: $WTP/.proof-cache -> " <<<"$ERR"
check "T-c: failing mv: prover not launched" [ ! -e "$T/fake.count" ]
check "T-c: failing mv: worktree sentinel still in place" [ -f "$WT/.proof-cache/sentinel" ]
check "T-c: failing mv: no purge (three older archives and this run's partial one kept)" [ "$(archives)" -eq 4 ]
rm -f "$T/mv.fail"

# ---------------------------------------------------------------------------
# T-d: a source that is a symbolic link, or resolves outside the worktree: refused before any move
# ---------------------------------------------------------------------------
new_worktree
rm -rf "$WT/.proof-cache"
ln -s "$T/outside" "$WT/.proof-cache"
cold -- -k
check "T-d: symlinked cache root: exit 2" [ "$RC" -eq 2 ]
check "T-d: symlinked cache root: message" grep -q "is a symbolic link" <<<"$ERR"
check "T-d: symlinked cache root: outside file untouched" [ -f "$T/outside/keep" ]
check "T-d: symlinked cache root: prover not launched" [ ! -e "$T/fake.count" ]
check "T-d: symlinked cache root: no archive created" [ "$(archives)" -eq 0 ]

new_worktree
rm -rf "$WT/libs/cli/obj"
mkdir -p "$T/outside/obj/gnatprove"
echo keep >"$T/outside/obj/gnatprove/sentinel"
ln -s "$T/outside/obj" "$WT/libs/cli/obj"
cold -- -k
check "T-d: crate dir resolving outside: exit 2" [ "$RC" -eq 2 ]
check "T-d: crate dir resolving outside: message" grep -q "resolves outside the worktree" <<<"$ERR"
check "T-d: crate dir resolving outside: nothing moved (cache root kept)" \
   [ -f "$WT/.proof-cache/sentinel" ]
check "T-d: crate dir resolving outside: outside tree untouched" [ -f "$T/outside/obj/gnatprove/sentinel" ]
check "T-d: crate dir resolving outside: prover not launched" [ ! -e "$T/fake.count" ]

# ---------------------------------------------------------------------------
# T-g: PROOF_CACHE_DIR inside the worktree is the cache root that is archived and captured
# ---------------------------------------------------------------------------
new_worktree
mkdir -p "$WT/cache-dir"
echo stale >"$WT/cache-dir/sentinel"
set +e
OUT=$(cd "$WT" && PROOF_CACHE_DIR="$WTP/cache-dir" REMOTE_GATE_STATE="$STATE_T" REMOTE_GATE_SLUG="$SLUG_T" \
   bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
ARCHIVE=$(find "$STATE_T/proof-archive" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' | head -1)
check "T-g: PROOF_CACHE_DIR: exit 0" [ "$RC" -eq 0 ]
check "T-g: PROOF_CACHE_DIR: its sentinel archived" [ -f "$(archived "$WTP/cache-dir")/sentinel" ]
check "T-g: PROOF_CACHE_DIR: prover got that root" grep -q "^launch 1 root=$WTP/cache-dir " "$T/fake.log"
check "T-g: PROOF_CACHE_DIR: capture under that root" grep -qx 'capture 1' \
   "$WT/cache-dir/fake-token/cli/last-run.txt"
check "T-g: PROOF_CACHE_DIR: the default .proof-cache is not touched" [ -f "$WT/.proof-cache/sentinel" ]

# ---------------------------------------------------------------------------
# T-h: refusals before any move: no REMOTE_GATE_STATE, a state dir inside the worktree, no slug
# ---------------------------------------------------------------------------
new_worktree
set +e
OUT=$(cd "$WT" && env -u REMOTE_GATE_STATE REMOTE_GATE_SLUG="$SLUG_T" bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "T-h: no REMOTE_GATE_STATE: exit 2" [ "$RC" -eq 2 ]
check "T-h: no REMOTE_GATE_STATE: message" grep -q "REMOTE_GATE_STATE is not set" "$T/err"
check "T-h: no REMOTE_GATE_STATE: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

mkdir -p "$WT/inside-state"
set +e
OUT=$(cd "$WT" && REMOTE_GATE_STATE="$WTP/inside-state" REMOTE_GATE_SLUG=inside-state \
   bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "T-h: state dir inside the worktree: exit 2" [ "$RC" -eq 2 ]
check "T-h: state dir inside the worktree: message" grep -q "is inside the worktree" "$T/err"
check "T-h: state dir inside the worktree: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

set +e
OUT=$(cd "$WT" && env -u REMOTE_GATE_SLUG REMOTE_GATE_STATE="$STATE_T" bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "T-h: no REMOTE_GATE_SLUG: exit 2" [ "$RC" -eq 2 ]
check "T-h: no REMOTE_GATE_SLUG: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

check "T-h: --help documents the cold start" \
   grep -q "prove from a cold start" <(cd "$WT" && bash "$WT/tools/prove_cold.sh" --help)

# ---------------------------------------------------------------------------
# Slug (R0-R1): the state dir must be the one of the slug; a slug that is not one path component is
# refused before any move. Nothing is moved, the older archives stay.
# ---------------------------------------------------------------------------
for bad_slug in '' other-slug a/b . ..; do
   new_worktree
   seed 20260101T000000Z
   SLUG_ARG=$bad_slug cold -- -k
   check "R0: slug '$bad_slug' refused: exit 2" [ "$RC" -eq 2 ]
   check "R0: slug '$bad_slug' refused: message" grep -q "REMOTE_GATE_SLUG\|is not the state dir" <<<"$ERR"
   check "R0: slug '$bad_slug' refused: archive kept, prover not launched" r0_kept
done

# ---------------------------------------------------------------------------
# Refusal: proof-archive is a symbolic link (or not a directory): exit 2, nothing moved
# ---------------------------------------------------------------------------
new_worktree
ln -s "$T/outside" "$STATE_T/proof-archive"
cold -- -k
check "R6: proof-archive a symbolic link: exit 2" [ "$RC" -eq 2 ]
check "R6: proof-archive a symbolic link: message" grep -q "is a symbolic link or not a directory" <<<"$ERR"
check "R6: proof-archive a symbolic link: outside untouched" [ -f "$T/outside/keep" ]
check "R6: proof-archive a symbolic link: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

# ---------------------------------------------------------------------------
# R1: the oldest archives are deleted; the KEEP newest stay (this run's included). Trash is never
# called. A same-second pair is ordered by its numeric suffix, not by name length (R1b).
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z complete
seed 20260102T000000Z
seed 20260103T000000Z
TRASH_LOG=$T/trash.log
mkdir -p "$T/trashbin"
cat >"$T/trashbin/trash" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$1" >>"$TRASH_LOG"
EOF
chmod +x "$T/trashbin/trash"
cold_with "$T/shim:$T/trashbin:$PATH" -- -k
check "R1: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R1: two archives left: this run's and the newest older one" [ "$(archives)" -eq 2 ]
check "R1: the newest older archive kept" [ -f "$STATE_T/proof-archive/20260103T000000Z/01-old/sentinel" ]
check "R1: the two oldest archives deleted (complete marker one included)" \
   gone "$STATE_T/proof-archive/20260101T000000Z" "$STATE_T/proof-archive/20260102T000000Z"
check "R1: deletion is reported with the space freed" \
   grep -q 'prove_cold: deleted old proof archive 20260101T000000Z ([0-9]* KiB freed)' <<<"$OUT"
check "R1: trash is never called" [ ! -e "$TRASH_LOG" ]
check "R1: no intent or renamed leftover remains" \
   [ -z "$(ls -A "$STATE_T/proof-archive/.pruning")" ]
check "R1: no staging directory remains" [ -z "$(find "$STATE_T/proof-archive" -maxdepth 1 -name '.pruning.*')" ]
check "R1: the pruning directory is mode 700" [ "$(stat -c %a "$STATE_T/proof-archive/.pruning")" = 700 ]
check "R1: another slug's archive untouched" [ -f "$OTHER_T/proof-archive/20260101T000000Z/keep" ]
check "R1: outside tree untouched" [ -f "$T/outside/keep" ]
check "R1: the prover was launched once" [ "$(launches)" -eq 1 ]

new_worktree
seed 20260105T000000Z
seed 20260105T000000Z-9
seed 20260105T000000Z-10
cold -- -k
check "R1b: same-second archives: the plain one and -9 deleted" \
   gone "$STATE_T/proof-archive/20260105T000000Z" "$STATE_T/proof-archive/20260105T000000Z-9"
check "R1b: same-second archives: -10 kept" [ -d "$STATE_T/proof-archive/20260105T000000Z-10" ]
check "R1b: same-second archives: two archives left (-10 and this run's)" [ "$(archives)" -eq 2 ]

# ---------------------------------------------------------------------------
# R2: the clock set back: this run's archive is kept even though the others are newer; KEEP=1
# ---------------------------------------------------------------------------
new_worktree
seed 20260301T000000Z
seed 20260302T000000Z
set +e
OUT=$(cd "$WT" && PATH="$T/datebin:$T/shim:$PATH" REMOTE_GATE_PROOF_ARCHIVES_KEEP=1 \
   REMOTE_GATE_STATE="$STATE_T" REMOTE_GATE_SLUG="$SLUG_T" bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "R2: clock back: exit 0" [ "$RC" -eq 0 ]
check "R2: clock back: only this run's archive is left" [ "$(archives)" -eq 1 ]
check "R2: clock back: this run's archive is the one kept" [ -d "$STATE_T/proof-archive/20260101T000000Z" ]

# ---------------------------------------------------------------------------
# R3: KEEP not a number of the archive count is refused (see R4 for the values), and a huge KEEP is
# accepted: nothing is deleted, no error
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
export REMOTE_GATE_PROOF_ARCHIVES_KEEP=99999999999999999999
cold -- -k
unset REMOTE_GATE_PROOF_ARCHIVES_KEEP
check "R3: huge KEEP: exit 0" [ "$RC" -eq 0 ]
check "R3: huge KEEP: nothing deleted (three archives and this run's)" [ "$(archives)" -eq 4 ]
check "R3: huge KEEP: no warning" [ -z "$(grep WARNING <<<"$ERR")" ]

for v in 0 abc '' 01 -1 1.5; do
   new_worktree
   seed 20260101T000000Z
   seed 20260102T000000Z
   seed 20260103T000000Z
   export REMOTE_GATE_PROOF_ARCHIVES_KEEP=$v
   cold -- -k
   unset REMOTE_GATE_PROOF_ARCHIVES_KEEP
   check "R4: KEEP='$v' refused: exit 2" [ "$RC" -eq 2 ]
   check "R4: KEEP='$v' refused: message" grep -q "must be a positive integer, got '$v'" <<<"$ERR"
   check "R4: KEEP='$v' refused: nothing moved (three archives, sentinels in place)" \
      [ "$(archives)" -eq 3 ]
   check "R4: KEEP='$v' refused: prover not launched" [ ! -e "$T/fake.count" ]
done

# ---------------------------------------------------------------------------
# R5: foreign entries of proof-archive are never touched
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
mkdir -p "$STATE_T/proof-archive/scratch" "$STATE_T/proof-archive/20260101T000000Z-x"
mkdir -p "$STATE_T/proof-archive/20260101T000000Z-1"
echo n >"$STATE_T/proof-archive/notes.txt"
ln -s "$T/outside" "$STATE_T/proof-archive/20260100T000000Z"
cold -- -k
check "R5: foreign entries: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R5: the two oldest candidates deleted" \
   gone "$STATE_T/proof-archive/20260101T000000Z" "$STATE_T/proof-archive/20260102T000000Z"
check "R5: directory not named as an archive: untouched" [ -d "$STATE_T/proof-archive/scratch" ]
check "R5: file in proof-archive: untouched" [ -f "$STATE_T/proof-archive/notes.txt" ]
check "R5: name with a bad suffix: untouched" [ -d "$STATE_T/proof-archive/20260101T000000Z-x" ]
check "R5: suffix -1 is not an archive name: untouched" [ -d "$STATE_T/proof-archive/20260101T000000Z-1" ]
check "R5: symbolic link named as an archive: untouched" [ -L "$STATE_T/proof-archive/20260100T000000Z" ]
check "R5: outside tree untouched" [ -f "$T/outside/keep" ]

# ---------------------------------------------------------------------------
# R7: a doubtful candidate with a valid second victim: nothing deleted, a WARNING names it
# ---------------------------------------------------------------------------
for doubt in moves-link moves-missing foreign bad-dst missing-dst; do
   new_worktree
   seed 20260101T000000Z
   seed 20260102T000000Z
   seed 20260103T000000Z
   d=$STATE_T/proof-archive/20260101T000000Z
   case $doubt in
      moves-link) rm -f "$d/moves.txt"; ln -s "$T/outside/keep" "$d/moves.txt" ;;
      moves-missing) rm -f "$d/moves.txt" ;;
      foreign) echo x >"$d/extra" ;;
      bad-dst) printf '%s\t%s\n' "$T/old-src/x" "$d/99-missing" >"$d/moves.txt" ;;
      missing-dst) rm -rf "$d/01-old" ;;
   esac
   cold -- -k
   check "R7: $doubt: exit status is the prover's (0)" [ "$RC" -eq 0 ]
   check "R7: $doubt: nothing deleted (three archives left, the second victim too)" [ "$(archives)" -eq 4 ]
   check "R7: $doubt: WARNING names the archive" grep -q "prove_cold: WARNING: $d" <<<"$ERR"
   check "R7: $doubt: the prover was still launched" [ "$(launches)" -eq 1 ]
done

# ---------------------------------------------------------------------------
# R8: a writable directory (group or others): nothing deleted
# ---------------------------------------------------------------------------
for dir_mode in archives state; do
   new_worktree
   seed 20260101T000000Z
   seed 20260102T000000Z
   seed 20260103T000000Z
   if [ "$dir_mode" = archives ]; then target=$STATE_T/proof-archive; else target=$STATE_T; fi
   chmod o+w "$target"
   cold -- -k
   chmod o-w "$target"
   check "R8: $dir_mode writable by others: nothing deleted" [ "$(archives)" -eq 4 ]
   check "R8: $dir_mode writable by others: WARNING" grep -q "writable by its group or others" <<<"$ERR"
done

# ---------------------------------------------------------------------------
# R9: mount table doubts: a mount point at or below proof-archive, or an unreadable table: nothing
# deleted; an unrelated mount point does not stop the purge.
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
printf '36 35 98:0 / %s rw - ext4 /dev/x rw\n' "$STATE_T/proof-archive/sub" >"$T/mountinfo"
PROVE_COLD_MOUNTINFO=$T/mountinfo cold -- -k
check "R9: mount point below proof-archive: nothing deleted" [ "$(archives)" -eq 4 ]
check "R9: mount point below proof-archive: WARNING" grep -q "a mount point is at or below it" <<<"$ERR"

new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
PROVE_COLD_MOUNTINFO=$T/unreadable cold -- -k
check "R9: unreadable mount table: nothing deleted" [ "$(archives)" -eq 4 ]
check "R9: unreadable mount table: WARNING" grep -q "mount table unreadable" <<<"$ERR"

new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
printf '36 35 98:0 / %s rw - ext4 /dev/x rw\n' "$T/elsewhere" >"$T/mountinfo"
PROVE_COLD_MOUNTINFO=$T/mountinfo cold -- -k
check "R9: unrelated mount point: the two oldest deleted" [ "$(archives)" -eq 2 ]

# ---------------------------------------------------------------------------
# R10: an interrupted deletion is finished by the next run, from its intent: the RECORDED destination
# (a victim in its private .pruning.XXXXXX staging directory) has the recorded device and inode; the
# whole staging directory is removed.
# ---------------------------------------------------------------------------
PA=$STATE_T/proof-archive
PRUNING=$PA/.pruning
# stages_left: the count of .pruning.* staging directories directly under proof-archive.
stages_left() { find "$PA" -mindepth 1 -maxdepth 1 -name '.pruning.*' | wc -l | tr -d ' '; }
# intent_for NAME DEST [DEV INO]: writes NAME's intent with that destination (device and inode of DEST
# when it exists, else 1 1).
intent_for() {
   local dv=${3:-1}' '${4:-1}
   if [ $# -lt 3 ] && [ -e "$2" ]; then dv=$(devino "$2"); fi
   mkdir -p "$PRUNING"
   chmod 700 "$PRUNING"
   printf 'name=%s\ndev=%s\ninode=%s\ndest=%s\n' "$1" "${dv% *}" "${dv#* }" "$2" >"$PRUNING/$1.intent"
}
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
mkdir -m 700 "$PA/.pruning.AbC123"
mv "$PA/20260101T000000Z" "$PA/.pruning.AbC123/victim"
intent_for 20260101T000000Z "$PA/.pruning.AbC123/victim"
cold -- -k
check "R10: interrupted deletion: exit 0" [ "$RC" -eq 0 ]
check "R10: interrupted deletion: the recorded staging directory removed" gone "$PA/.pruning.AbC123"
check "R10: interrupted deletion: its intent removed" [ ! -e "$PRUNING/20260101T000000Z.intent" ]
check "R10: interrupted deletion: the next candidate deleted too (two left)" [ "$(archives)" -eq 2 ]
check "R10: no staging directory left" [ "$(stages_left)" -eq 0 ]

# R10b: an intent whose destination is gone: the intent is removed, its EMPTY staging directory too
# (rmdir), and the purge goes on
new_worktree
seed 20260102T000000Z
seed 20260103T000000Z
seed 20260104T000000Z
mkdir -m 700 "$PA/.pruning.AbC123"
intent_for 20260101T000000Z "$PA/.pruning.AbC123/victim"
cold -- -k
check "R10b: absent destination: intent dropped" [ ! -e "$PRUNING/20260101T000000Z.intent" ]
check "R10b: absent destination: its empty staging directory removed" gone "$PA/.pruning.AbC123"
check "R10b: absent destination: purge went on (two oldest deleted)" \
   gone "$PA/20260102T000000Z" "$PA/20260103T000000Z"

# R10c: an intent whose device and inode differ from its destination: nothing deleted
new_worktree
seed 20260102T000000Z
seed 20260103T000000Z
seed 20260104T000000Z
mkdir -p "$PA/.pruning.AbC123/victim"
echo keep >"$PA/.pruning.AbC123/victim/sentinel"
intent_for 20260101T000000Z "$PA/.pruning.AbC123/victim" 1 1
cold -- -k
check "R10c: discordant intent: nothing deleted" [ "$(archives)" -eq 4 ]
check "R10c: discordant intent: destination kept" [ -f "$PA/.pruning.AbC123/victim/sentinel" ]
check "R10c: discordant intent: WARNING" grep -q "device and inode differ" <<<"$ERR"

# R10e: a staging directory that holds more than its victim: nothing deleted, both kept
new_worktree
seed 20260102T000000Z
seed 20260103T000000Z
seed 20260104T000000Z
mkdir -p "$PA/.pruning.AbC123/victim" "$PA/.pruning.AbC123/other"
echo keep >"$PA/.pruning.AbC123/other/sentinel"
intent_for 20260101T000000Z "$PA/.pruning.AbC123/victim"
cold -- -k
check "R10e: extra entry in the staging directory: nothing deleted" [ "$(archives)" -eq 4 ]
check "R10e: extra entry in the staging directory: kept" [ -f "$PA/.pruning.AbC123/other/sentinel" ]
check "R10e: extra entry in the staging directory: WARNING" grep -q "not exactly its victim" <<<"$ERR"

# R10d: an unreadable intent: nothing deleted
new_worktree
seed 20260102T000000Z
seed 20260103T000000Z
seed 20260104T000000Z
mkdir -p "$PRUNING"
chmod 700 "$PRUNING"
echo garbage >"$PRUNING/20260101T000000Z.intent"
cold -- -k
check "R10d: unreadable intent: nothing deleted" [ "$(archives)" -eq 4 ]
check "R10d: unreadable intent: WARNING" grep -q "unreadable or foreign intent" <<<"$ERR"

# R10f: an intent whose destination is not of the staging shape is refused (WARNING, nothing deleted),
# even when the device and inode match: the earlier .pruning-<name>, a child other than victim, a
# staging directory below another directory, a suffix that mktemp does not make.
for bad in ".pruning-20260101T000000Z" ".pruning.AbC123/other" "sub/.pruning.AbC123/victim" \
   ".pruning.AbC12/victim" ".pruning.AbC-23/victim"; do
   new_worktree
   seed 20260102T000000Z
   seed 20260103T000000Z
   seed 20260104T000000Z
   mkdir -p "$PA/$bad"
   echo keep >"$PA/$bad/sentinel"
   intent_for 20260101T000000Z "$PA/$bad"
   cold -- -k
   check "R10f: intent destination $bad: refused, nothing deleted" [ "$(archives)" -eq 4 ]
   check "R10f: intent destination $bad: kept" [ -f "$PA/$bad/sentinel" ]
   check "R10f: intent destination $bad: WARNING" grep -q "unreadable or foreign intent" <<<"$ERR"
   check "R10f: intent destination $bad: the prover still ran (exit 0)" [ "$RC" -eq 0 ]
done

# R11: a failing rm: the step RC is the prover's, a WARNING names the archive, the staged victim is kept
# with its intent; the next run (rm working again) finishes the deletion.
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
: >"$T/rm.fail"
FAKE_EXIT=3 cold -- -k
check "R11: failing rm: step RC is the prover's (3)" [ "$RC" -eq 3 ]
check "R11: failing rm: WARNING names the archive" grep -q "prove_cold: WARNING: .*20260101T000000Z" <<<"$ERR"
R11_DEST=$(sed -n 's/^dest=//p' "$PRUNING/20260101T000000Z.intent" 2>/dev/null || true)
check "R11: failing rm: the staged archive is kept for the next run" [ -f "$R11_DEST/01-old/sentinel" ]
check "R11: failing rm: its intent is kept for the next run" [ -f "$PRUNING/20260101T000000Z.intent" ]
check "R11: failing rm: the unused staging directory was released" [ "$(stages_left)" -eq 1 ]
rm -f "$T/rm.fail"
cold -- -k
check "R11: next run: exit 0" [ "$RC" -eq 0 ]
check "R11: next run: the interrupted deletion finished" \
   gone "${R11_DEST%/victim}" "$PRUNING/20260101T000000Z.intent"
check "R11: next run: no staging directory left" [ "$(stages_left)" -eq 0 ]

# R14: the staging name is never computed. A directory with content at the earlier predictable name
# .pruning-<name>, and a random-looking .pruning.XXXXXX that no intent records, are never touched
# (the script's rule: no name pattern is ever swept), and the purge still deletes the two oldest.
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
mkdir -p "$PA/.pruning-20260101T000000Z" "$PA/.pruning.ZzZz99"
echo keep >"$PA/.pruning-20260101T000000Z/sentinel"
echo keep >"$PA/.pruning.ZzZz99/sentinel"
cold -- -k
check "R14: squatted old staging name: the two oldest deleted" gone "$PA/20260101T000000Z" "$PA/20260102T000000Z"
check "R14: squatted old staging name: its content kept" [ -f "$PA/.pruning-20260101T000000Z/sentinel" ]
check "R14: unrecorded .pruning.XXXXXX: its content kept" [ -f "$PA/.pruning.ZzZz99/sentinel" ]
check "R14: only the unrecorded staging directory is left" [ "$(stages_left)" -eq 1 ]
check "R14: no WARNING" [ -z "$ERR" ]

# R15: mktemp fails: the WARNING path, nothing deleted, the prover runs, its RC is the step's. A failure
# on the second staging directory deletes nothing either (all are made before the first deletion), and
# the first one, empty, is released.
mkdir -p "$T/mktempbin"
REAL_MKTEMP=$(command -v mktemp)
cat >"$T/mktempbin/mktemp" <<EOF
#!/usr/bin/env bash
case "\$*" in
   *.pruning.*)
      n=\$(( \$(cat "$T/mktemp.count" 2>/dev/null || echo 0) + 1 ))
      echo "\$n" >"$T/mktemp.count"
      [ "\$n" -gt "\${MKTEMP_OK:-0}" ] && exit 1 ;;
esac
exec "$REAL_MKTEMP" "\$@"
EOF
chmod +x "$T/mktempbin/mktemp"
for ok in 0 1; do
   new_worktree
   rm -f "$T/mktemp.count"
   seed 20260101T000000Z
   seed 20260102T000000Z
   seed 20260103T000000Z
   MKTEMP_OK=$ok FAKE_EXIT=3 cold_with "$T/shim:$T/mktempbin:$PATH" -- -k
   check "R15: mktemp fails after $ok: step RC is the prover's (3)" [ "$RC" -eq 3 ]
   check "R15: mktemp fails after $ok: nothing deleted" [ "$(archives)" -eq 4 ]
   check "R15: mktemp fails after $ok: WARNING" grep -q "cannot create a staging directory" <<<"$ERR"
   check "R15: mktemp fails after $ok: no staging directory left" [ "$(stages_left)" -eq 0 ]
   check "R15: mktemp fails after $ok: the prover was launched once" [ "$(launches)" -eq 1 ]
done

# ---------------------------------------------------------------------------
# R12: an archive without complete but with an exact manifest is deleted (earlier layout); and a
# run in which the prover fails does not change the purge
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
FAKE_EXIT=5 cold -- -k
check "R12: old archive without the end marker deleted" [ ! -e "$STATE_T/proof-archive/20260101T000000Z" ]
check "R12: prover failure: its RC is kept (5)" [ "$RC" -eq 5 ]

# R12b: KEEP at the archive count (three older and this run's): nothing deleted; KEEP one less: the oldest
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
export REMOTE_GATE_PROOF_ARCHIVES_KEEP=4
cold -- -k
unset REMOTE_GATE_PROOF_ARCHIVES_KEEP
check "R12b: KEEP equal to the count: nothing deleted" [ "$(archives)" -eq 4 ]

new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
export REMOTE_GATE_PROOF_ARCHIVES_KEEP=3
cold -- -k
unset REMOTE_GATE_PROOF_ARCHIVES_KEEP
check "R12b: KEEP one less than the count: only the oldest deleted" \
   gone "$STATE_T/proof-archive/20260101T000000Z"
check "R12b: KEEP one less than the count: three archives left" [ "$(archives)" -eq 3 ]

# ---------------------------------------------------------------------------
# R13: the trash command is not on the PATH of the step: the purge does not need it
# ---------------------------------------------------------------------------
new_worktree
seed 20260101T000000Z
seed 20260102T000000Z
seed 20260103T000000Z
cold -- -k
check "R13: no trash on PATH: purge done (two oldest deleted)" [ "$(archives)" -eq 2 ]

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "prove-cold self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "prove-cold self-test: all $CASES checks passed"
