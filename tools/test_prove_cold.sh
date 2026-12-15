#!/usr/bin/env bash
# test_prove_cold.sh - self-test of tools/prove_cold.sh on a fixture worktree (no Ada, no network).
#
# The fixture worktree holds the real prove_cold.sh and prove_lib.sh, a fake tools/prove.sh that
# checks the cold start (no VC cache, no GNATprove tree, PROOF_CACHE=off) and publishes a fresh
# capture, and a state dir standing for REMOTE_GATE_STATE. A PATH shim for mv fails on demand
# (while $T/mv.fail exists) to exercise the move-failure path. Nothing touches a real prover.
#
# Usage: tools/test_prove_cold.sh        (also: gmake test-prove-cold)
set -euo pipefail
# The cases set the proof settings they need: an operator's values must not leak into them.
unset PROOF_CACHE PROOF_CACHE_DIR REMOTE_GATE_PROOF_ARCHIVES_KEEP

HERE=$(cd "$(dirname "$0")" && pwd -P)
T=$(mktemp -d "${TMPDIR:-/tmp}/prove-cold-test.XXXXXX")
trap 'rm -rf "$T"' EXIT
REAL_MV=$(command -v mv)
CRATES="common style reflow layout aclida_terminal cli docgen"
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

# The mv shim: fails while $T/mv.fail exists, otherwise runs the real mv.
mkdir -p "$T/shim"
cat >"$T/shim/mv" <<EOF
#!/usr/bin/env bash
if [ -e "$T/mv.fail" ]; then echo "mv: shim refusal" >&2; exit 1; fi
exec "$REAL_MV" "\$@"
EOF
chmod +x "$T/shim/mv"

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
EOF
   chmod +x "$WT/tools/prove.sh"
}

# A fresh fixture worktree with stale state: a VC cache sentinel and one sentinel per crate.
new_worktree() {
   rm -rf "$T/wt" "$T/state" "$T/outside" "$T/shared" "$T/fake.count" "$T/fake.log" "$T/mv.fail"
   WT=$T/wt
   mkdir -p "$WT/tools" "$T/state" "$T/outside" "$T/shared/.proof-cache"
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
   WTP=$(cd "$WT" && pwd -P)
   : >"$T/fake.log"
}

# cold ARGS...: runs the wrapper in the fixture worktree; sets RC, OUT (stdout) and ERR (stderr).
# COLD_PATH, when set, is the PATH of the run (retention cases choose whether `trash` is there).
cold() {
   set +e
   OUT=$(cd "$WT" && PATH="${COLD_PATH:-$T/shim:$PATH}" REMOTE_GATE_STATE="$T/state" \
      bash "$WT/tools/prove_cold.sh" "$@" \
      2>"$T/err")
   RC=$?
   ERR=$(cat "$T/err")
   set -e
}

archives() { find "$T/state/proof-archive" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l; }
archived() { awk -F'\t' -v s="$1" '$1 == s { print $2 }' "$ARCHIVE/moves.txt"; }
launches() { cat "$T/fake.count" 2>/dev/null || echo 0; }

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
ARCHIVE=$(find "$T/state/proof-archive" -mindepth 1 -maxdepth 1 -type d | head -1)
check "T-a: moves.txt lists 8 moves (cache root and 7 crates)" [ "$(wc -l <"$ARCHIVE/moves.txt")" -eq 8 ]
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
# ---------------------------------------------------------------------------
new_worktree
: >"$T/mv.fail"
cold -- -k
check "T-c: failing mv: exit 1" [ "$RC" -eq 1 ]
check "T-c: failing mv: message names the source" grep -q "prove_cold: mv failed: $WTP/.proof-cache -> " <<<"$ERR"
check "T-c: failing mv: prover not launched" [ ! -e "$T/fake.count" ]
check "T-c: failing mv: worktree sentinel still in place" [ -f "$WT/.proof-cache/sentinel" ]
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
OUT=$(cd "$WT" && PROOF_CACHE_DIR="$WTP/cache-dir" REMOTE_GATE_STATE="$T/state" bash "$WT/tools/prove_cold.sh" -- -k \
   2>"$T/err")
RC=$?
set -e
ARCHIVE=$(find "$T/state/proof-archive" -mindepth 1 -maxdepth 1 -type d | head -1)
check "T-g: PROOF_CACHE_DIR: exit 0" [ "$RC" -eq 0 ]
check "T-g: PROOF_CACHE_DIR: its sentinel archived" [ -f "$(archived "$WTP/cache-dir")/sentinel" ]
check "T-g: PROOF_CACHE_DIR: prover got that root" grep -q "^launch 1 root=$WTP/cache-dir " "$T/fake.log"
check "T-g: PROOF_CACHE_DIR: capture under that root" grep -qx 'capture 1' \
   "$WT/cache-dir/fake-token/cli/last-run.txt"
check "T-g: PROOF_CACHE_DIR: the default .proof-cache is not touched" [ -f "$WT/.proof-cache/sentinel" ]

# ---------------------------------------------------------------------------
# T-h: refusals before any move: no REMOTE_GATE_STATE, or a state dir inside the worktree
# ---------------------------------------------------------------------------
new_worktree
set +e
OUT=$(cd "$WT" && env -u REMOTE_GATE_STATE bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "T-h: no REMOTE_GATE_STATE: exit 2" [ "$RC" -eq 2 ]
check "T-h: no REMOTE_GATE_STATE: message" grep -q "REMOTE_GATE_STATE is not set" "$T/err"
check "T-h: no REMOTE_GATE_STATE: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

mkdir -p "$WT/inside-state"
set +e
OUT=$(cd "$WT" && REMOTE_GATE_STATE="$WTP/inside-state" bash "$WT/tools/prove_cold.sh" -- -k 2>"$T/err")
RC=$?
set -e
check "T-h: state dir inside the worktree: exit 2" [ "$RC" -eq 2 ]
check "T-h: state dir inside the worktree: message" grep -q "is inside the worktree" "$T/err"
check "T-h: state dir inside the worktree: nothing moved" [ -f "$WT/.proof-cache/sentinel" ]

check "T-h: --help documents the cold start" \
   grep -q "prove from a cold start" <(cd "$WT" && bash "$WT/tools/prove_cold.sh" --help)

# ---------------------------------------------------------------------------
# Retention (R1-R6): the KEEP newest archives stay, the older ones go to `trash`. The fake trash on
# PATH logs its argument and moves it aside (or fails while $T/trash.fail exists). "No trash" is a
# PATH made of the test machine's executables minus trash*, so the result does not depend on the host.
# ---------------------------------------------------------------------------
TRASH_LOG=$T/trash.log
TRASH_DIR=$T/trashed
mkdir -p "$T/trashbin"
cat >"$T/trashbin/trash" <<EOF
#!/usr/bin/env bash
# fake trash (test fixture): logs its argument, then moves it aside; fails while $T/trash.fail exists
printf '%s\n' "\$1" >>"$TRASH_LOG"
if [ -e "$T/trash.fail" ]; then echo "trash: shim failure" >&2; exit 1; fi
mkdir -p "$TRASH_DIR"
exec "$REAL_MV" -- "\$1" "$TRASH_DIR/"
EOF
chmod +x "$T/trashbin/trash"

# notrash_bin: links every executable of the current PATH into $T/notrash-bin, except trash*
notrash_bin() {
   local d f b
   local -a path_dirs
   local IFS=:
   read -r -a path_dirs <<<"$PATH"
   mkdir -p "$T/notrash-bin"
   for d in "${path_dirs[@]}"; do
      [ -d "$d" ] || continue
      for f in "$d"/*; do
         b=${f##*/}
         case "$b" in trash*) continue ;; esac
         [ -x "$f" ] && [ -f "$f" ] || continue
         [ -e "$T/notrash-bin/$b" ] || ln -s "$f" "$T/notrash-bin/$b"
      done
   done
}
notrash_bin
no_trash_linked() { [ ! -e "$T/notrash-bin/trash" ] && [ ! -e "$T/notrash-bin/trash-put" ]; }
check "R0: the no-trash PATH has no trash command" no_trash_linked

# seed NAME...: archive directories left by earlier runs, each with a sentinel
seed() {
   local name
   for name in "$@"; do
      mkdir -p "$T/state/proof-archive/$name"
      echo "old $name" >"$T/state/proof-archive/$name/sentinel"
   done
}
# cold_with PATH ARGS...: the cold run with the given PATH
cold_with() {
   local p=$1
   shift
   COLD_PATH=$p cold "$@"
}

new_worktree
seed 20260101T000000Z 20260102T000000Z 20260103T000000Z
: >"$TRASH_LOG"
cold_with "$T/shim:$T/trashbin:$PATH" -- -k
check "R1: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R1: this run's archive and the newest older one stay (2 archives)" [ "$(archives)" -eq 2 ]
check "R1: newest older archive still in proof-archive" [ -f "$T/state/proof-archive/20260103T000000Z/sentinel" ]
check "R1: the two oldest passed through trash, oldest first" \
   [ "$(cat "$TRASH_LOG")" = "$T/state/proof-archive/20260101T000000Z
$T/state/proof-archive/20260102T000000Z" ]
check "R1: trashed archives moved aside, not deleted" [ -f "$TRASH_DIR/20260101T000000Z/sentinel" ]
check "R1: stdout names the trashed archive" grep -q 'prove_cold: trashed old proof archive 20260101T000000Z' <<<"$OUT"
check "R1: the prover was launched once" [ "$(launches)" -eq 1 ]

new_worktree
seed 20260101T000000Z 20260102T000000Z 20260103T000000Z
: >"$TRASH_LOG"
cold_with "$T/shim:$T/notrash-bin" -- -k
check "R2: no trash: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R2: no trash: warning names the missing command" grep -q 'trash is not installed' <<<"$ERR"
check "R2: no trash: all four archives kept" [ "$(archives)" -eq 4 ]
check "R2: no trash: no trash call" [ ! -s "$TRASH_LOG" ]
check "R2: no trash: old sentinels still in place" [ -f "$T/state/proof-archive/20260101T000000Z/sentinel" ]
check "R2: no trash: the prover was still launched" [ "$(launches)" -eq 1 ]

new_worktree
seed 20260101T000000Z 20260102T000000Z 20260103T000000Z
: >"$TRASH_LOG"
: >"$T/trash.fail"
cold_with "$T/shim:$T/trashbin:$PATH" -- -k
rm -f "$T/trash.fail"
check "R3: failing trash: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R3: failing trash: failure reported" grep -q "trash failed for $T/state/proof-archive/20260101T000000Z" <<<"$ERR"
check "R3: failing trash: nothing removed (four archives)" [ "$(archives)" -eq 4 ]
check "R3: failing trash: both oldest were tried" [ "$(wc -l <"$TRASH_LOG")" -eq 2 ]
check "R3: failing trash: the prover was still launched" [ "$(launches)" -eq 1 ]

for v in 0 abc '' 01 -1 1.5; do
   new_worktree
   seed 20260101T000000Z 20260102T000000Z 20260103T000000Z
   export REMOTE_GATE_PROOF_ARCHIVES_KEEP=$v
   cold -- -k
   unset REMOTE_GATE_PROOF_ARCHIVES_KEEP
   check "R4: KEEP='$v' refused: exit 2" [ "$RC" -eq 2 ]
   check "R4: KEEP='$v' refused: message" grep -q "must be a positive integer, got '$v'" <<<"$ERR"
   check "R4: KEEP='$v' refused: nothing moved (three archives, sentinels in place)" \
      [ "$(archives)" -eq 3 ]
   check "R4: KEEP='$v' refused: prover not launched" [ ! -e "$T/fake.count" ]
done

new_worktree
seed 20260101T000000Z 20260102T000000Z
mkdir -p "$T/state/proof-archive/scratch" "$T/state/proof-archive/20260101T000000Z-x"
echo n >"$T/state/proof-archive/notes.txt"
ln -s "$T/outside" "$T/state/proof-archive/20260100T000000Z"
: >"$TRASH_LOG"
cold_with "$T/shim:$T/trashbin:$PATH" -- -k
check "R5: foreign entries: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R5: only the oldest archive was trashed" [ "$(wc -l <"$TRASH_LOG")" -eq 1 ]
check "R5: only the oldest archive was trashed (its name)" \
   [ "$(cat "$TRASH_LOG")" = "$T/state/proof-archive/20260101T000000Z" ]
check "R5: directory not named as an archive: untouched" [ -d "$T/state/proof-archive/scratch" ]
check "R5: file in proof-archive: untouched" [ -f "$T/state/proof-archive/notes.txt" ]
check "R5: name with a bad suffix: untouched" [ -d "$T/state/proof-archive/20260101T000000Z-x" ]
check "R5: symbolic link named as an archive: untouched" [ -L "$T/state/proof-archive/20260100T000000Z" ]
check "R5: outside tree untouched" [ -f "$T/outside/keep" ]

new_worktree
seed 20260105T000000Z 20260105T000000Z-9 20260105T000000Z-10
: >"$TRASH_LOG"
cold_with "$T/shim:$T/trashbin:$PATH" -- -k
check "R6: same-second archives: exit status is the prover's (0)" [ "$RC" -eq 0 ]
check "R6: same-second archives: -9 and the first one trashed, -10 kept (numeric suffix order)" \
   [ "$(cat "$TRASH_LOG")" = "$T/state/proof-archive/20260105T000000Z
$T/state/proof-archive/20260105T000000Z-9" ]
check "R6: same-second archives: -10 kept" [ -d "$T/state/proof-archive/20260105T000000Z-10" ]
check "R6: same-second archives: two archives left" [ "$(archives)" -eq 2 ]

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "prove-cold self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "prove-cold self-test: all $CASES checks passed"
