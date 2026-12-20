#!/usr/bin/env bash
# prove_cold.sh - the `prove` gate step: archive the proof caches, then prove from a cold start.
#
#   tools/prove_cold.sh [-- ARGS...]    the step command of tools/gate_steps.txt is `-- -k`
#   tools/prove_cold.sh --help
#
# Run by the gate drivers only (tools/remote_gate.sh, tools/local_gate.sh) as the command of the
# `prove` step; they set REMOTE_GATE_STATE to the step state dir, outside the worktree, and
# REMOTE_GATE_SLUG to the slug that names that dir. The step never reuses a VC cache or a GNATprove
# result tree left by an earlier run:
#
#   1. Archive, by `mv` (never rm), the proof cache root (.proof-cache, or
#      PROOF_CACHE_DIR when it is set) and the GNATprove result tree of each proved crate
#      (libs/<crate>/obj/gnatprove, see prove_proof_dir in tools/prove_lib.sh), into
#      $REMOTE_GATE_STATE/proof-archive/<UTC AAAAMMJJTHHMMSSZ>/. The directory gets moves.txt, one
#      line per move: <source><TAB><archived path>, then the empty end marker `complete` once the
#      last move is done. Every source is checked first: it must resolve inside the worktree and must
#      not be a symbolic link, else nothing is moved.
#   2. Retention (below), then recreate an empty cache root, then run tools/prove.sh ARGS with
#      PROOF_CACHE=off and PROOF_CACHE_DIR set to that root. PROOF_CACHE=off only skips the
#      --memcached-server option (prove.sh crate_switches and the dependency path); the captures
#      tools/prove_diff.sh reads (last-run.txt) are still published, and they are the new ones.
#
# Retention, after the end marker and before step 2: only the REMOTE_GATE_PROOF_ARCHIVES_KEEP newest
# archives of $REMOTE_GATE_STATE/proof-archive/ stay (default 2, this run's archive included). The
# older ones are DELETED: renamed into a fresh private staging directory proof-archive/.pruning.XXXXXX/victim
# (mktemp -d, mode 0700; never a computed name that may already exist), then that staging directory is
# removed. Newest is by name: the UTC timestamp, then the -N suffix as a number, never by mtime.
# Nothing else is ever deleted.
# The purge is all or nothing for the run: every check below passes first, or nothing is deleted.
#   - Candidates: direct sub-directories, not links, named like an archive (suffix -2 to -100). The
#     other entries of proof-archive/ (names not of that form, files, links) are never touched.
#   - A candidate is deleted only when its moves.txt is a regular file and its entries are exactly
#     moves.txt, the optional complete marker and the destinations listed in moves.txt.
#   - Doubt, nothing deleted: $REMOTE_GATE_STATE or proof-archive writable by its group or others; a
#     mount point at or below proof-archive; a mount table that cannot be read (Linux
#     /proc/self/mountinfo, else the `mount` output; PROVE_COLD_MOUNTINFO replaces the table, for the
#     self-test only); a candidate that does not conform; an intent that is unreadable or discordant.
#   - Deletion: one staging directory per victim is created before the first deletion (a failed
#     mktemp: nothing deleted). An intent proof-archive/.pruning/<name>.intent (name, device, inode,
#     destination) is written before the rename; its destination must be exactly
#     proof-archive/.pruning.<6 mktemp characters>/victim, else the intent is refused. A run killed in
#     the middle is finished by the next run, from that intent only: the recorded destination must
#     still have the recorded device and inode, and be the only entry of its staging directory; then
#     that staging directory is removed. No name pattern is ever swept: a .pruning.XXXXXX or an old
#     .pruning-<name> that no intent records is never touched (an empty staging directory whose intent
#     is dropped is removed by rmdir, which cannot remove content).
#   - Trust model: a same-UID process that tampers with a staging directory between the operations is
#     out of scope (the staging directory is 0700; the gate's state dir is not shared).
#   - A WARNING on stderr names the path and the reason. Retention never fails the step and never
#     changes its RC. `trash` is not used.
#
# Unchanged on purpose: the proof budget (no --steps, timeout or Proof_Switches change) and the
# baselines. A --resume that reuses a finished `prove` result never runs this script, so it
# archives nothing and deletes nothing. Local `gmake prove` and `tools/prove.sh` used directly stay
# incremental.
#
# Exit codes
#   1  a mkdir or mv failed, or the end marker could not be written: the proof did not start;
#      moves.txt lists the moves already done
#   2  refusal before any move: REMOTE_GATE_STATE unset, not a directory, or inside the worktree;
#      REMOTE_GATE_SLUG not one path component, or not the last component of REMOTE_GATE_STATE;
#      proof-archive a symbolic link or not a directory; PROOF_CACHE_DIR relative;
#      REMOTE_GATE_PROOF_ARCHIVES_KEEP not a positive integer (0 is refused: it does not mean "keep
#      none"); a source that is a symbolic link or resolves outside the worktree
#   other  the RC of tools/prove.sh

set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
ROOT=$(cd "$SCRIPT_DIR/.." && pwd -P)
# shellcheck source=tools/prove_lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/prove_lib.sh"

if [ "${1:-}" = --help ]; then
   sed -n '2,/^$/{s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"
   exit 0
fi

die_refused() { echo "prove_cold: $*" >&2; exit 2; }
die_move() { echo "prove_cold: $*" >&2; exit 1; }
# Retention doubts and failures: a WARNING only. The proof goes on and the step RC is unchanged.
skip_purge() { echo "prove_cold: WARNING: $1: $2; no old proof archive deleted this run" >&2; }
warn_purge() { echo "prove_cold: WARNING: $1: $2; the purge stops, the step result is unchanged" >&2; }

# An archive name: a UTC timestamp, then an optional -N suffix, N from 2 to 100 (see the archive loop).
ARCHIVE_RE='^[0-9]{8}T[0-9]{6}Z(-([2-9]|[1-9][0-9]|100))?$'
# A staging directory name: what `mktemp -d .../.pruning.XXXXXX` creates (GNU and BSD: 6 alphanumerics).
STAGE_RE='^\.pruning\.[A-Za-z0-9]{6}$'

[ -n "${REMOTE_GATE_STATE:-}" ] \
   || die_refused "REMOTE_GATE_STATE is not set: run the step through tools/remote_gate.sh or tools/local_gate.sh"
[ -d "$REMOTE_GATE_STATE" ] || die_refused "REMOTE_GATE_STATE is not a directory: $REMOTE_GATE_STATE"
STATE=$(cd "$REMOTE_GATE_STATE" && pwd -P)
case "$STATE/" in
   "$ROOT/"*) die_refused "REMOTE_GATE_STATE is inside the worktree ($STATE): the archive must stay outside it" ;;
esac

# The state dir is the one of the gate slug: both drivers name it after the slug.
SLUG=${REMOTE_GATE_SLUG-}
case "$SLUG" in
   ''|*/*|.|..) die_refused "REMOTE_GATE_SLUG must be one path component, got '$SLUG' (nothing was moved)" ;;
esac
[ "${STATE##*/}" = "$SLUG" ] \
   || die_refused "REMOTE_GATE_STATE ($STATE) is not the state dir of slug '$SLUG' (nothing was moved)"

CACHE_ROOT=$(prove_cache_root "$ROOT")
case "$CACHE_ROOT" in
   /*) ;;
   *) die_refused "PROOF_CACHE_DIR must be an absolute path: $CACHE_ROOT" ;;
esac

# Archives kept by the retention: a positive integer. 0, a leading zero, an empty or a non-numeric
# value is refused before any move; it never means "keep none".
KEEP=${REMOTE_GATE_PROOF_ARCHIVES_KEEP-2}
case "$KEEP" in
   ''|*[!0-9]*|0*)
      die_refused "REMOTE_GATE_PROOF_ARCHIVES_KEEP must be a positive integer, got '$KEEP' (nothing was moved)" ;;
esac

ARCHIVES="$STATE/proof-archive"
if [ -L "$ARCHIVES" ] || { [ -e "$ARCHIVES" ] && [ ! -d "$ARCHIVES" ]; }; then
   die_refused "$ARCHIVES is a symbolic link or not a directory (nothing was moved)"
fi
PRUNING="$ARCHIVES/.pruning"

# Physical location of a path, the final component kept as it is (a symbolic link is not followed).
physical_path() {
   local dir
   dir=$(cd -P -- "$(dirname -- "$1")" 2>/dev/null && pwd -P) || return 1
   printf '%s/%s\n' "$dir" "$(basename -- "$1")"
}

# The sources to archive, checked before the first move: each must exist, must not be a symbolic
# link, and must resolve inside the worktree.
SOURCES=()
add_source() { # $1: path
   local src=$1 phys
   if [ ! -e "$src" ] && [ ! -L "$src" ]; then return 0; fi
   if [ -L "$src" ]; then
      die_refused "$src is a symbolic link: refusing to move it (nothing was moved)"
   fi
   phys=$(physical_path "$src") || die_refused "cannot resolve $src (nothing was moved)"
   case "$phys" in
      "$ROOT"/*) ;;
      *) die_refused "$src resolves outside the worktree ($phys): refusing (nothing was moved)" ;;
   esac
   SOURCES+=("$src")
}

add_source "$CACHE_ROOT"
for crate in "${PROVE_CRATES[@]}"; do
   add_source "$(prove_proof_dir "$ROOT" "$crate")"
done

# stat helpers: GNU first, then BSD/macOS. The permission digits of a path, and "device inode".
mode_of() { stat -c '%a' -- "$1" 2>/dev/null || stat -f '%Lp' -- "$1" 2>/dev/null; }
devino() { stat -c '%d %i' -- "$1" 2>/dev/null || stat -f '%d %i' -- "$1" 2>/dev/null; }

# 0 when the group or the others can write $1, or when its mode cannot be read.
open_to_others() {
   local m
   m=$(mode_of "$1") || return 0
   m=${m: -3}
   [[ $m =~ ^[0-7]{3}$ ]] || return 0
   (( (8#${m:1:1} & 2) != 0 || (8#${m:2:1} & 2) != 0 ))
}

# Mount points, one per line, unescaped (\040 is a space, as in /proc/self/mountinfo). Fails when the
# table cannot be read or is empty.
unescape_mount() {
   local s=$1
   s=${s//\\040/ }
   s=${s//\\011/$'\t'}
   s=${s//\\012/$'\n'}
   s=${s//\\134/\\}
   printf '%s\n' "$s"
}
mount_points() {
   local table out point
   if [ -n "${PROVE_COLD_MOUNTINFO:-}" ] || [ -r /proc/self/mountinfo ]; then
      table=${PROVE_COLD_MOUNTINFO:-/proc/self/mountinfo}
      [ -r "$table" ] || return 1
      out=$(awk 'NF >= 5 { print $5 }' "$table") || return 1
   else
      out=$(mount 2>/dev/null | sed -n 's/^.* on \(.*\) (.*$/\1/p') || return 1
   fi
   [ -n "$out" ] || return 1
   while IFS= read -r point; do
      unescape_mount "$point"
   done <<<"$out"
}

# 0 when $1 is exactly what this script wrote: moves.txt a regular file whose lines are one move each,
# with a destination that is a direct child of $1 and exists; no entry besides moves.txt, the optional
# complete marker and those destinations. An empty moves.txt is a valid empty archive.
archive_ok() {
   local dir=$1 line src dst base entry name
   local allowed=$'\n'moves.txt$'\n'complete$'\n'
   [ -f "$dir/moves.txt" ] && [ ! -L "$dir/moves.txt" ] \
      || { skip_purge "$dir" "moves.txt is not a regular file"; return 1; }
   while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in
         *$'\t'*) ;;
         *) skip_purge "$dir" "moves.txt has a line without a tab"; return 1 ;;
      esac
      src=${line%%$'\t'*}
      dst=${line#*$'\t'}
      base=${dst##*/}
      case "$base" in
         ''|.|..|moves.txt|complete) skip_purge "$dir" "move destination not allowed: $dst"; return 1 ;;
      esac
      if [ -z "$src" ] || [ "$dst" != "$dir/$base" ]; then
         skip_purge "$dir" "move destination is not a direct child: $dst"; return 1
      fi
      case "$allowed" in
         *$'\n'"$base"$'\n'*) skip_purge "$dir" "destination listed twice: $base"; return 1 ;;
      esac
      if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
         skip_purge "$dir" "destination missing: $dst"; return 1
      fi
      allowed+="$base"$'\n'
   done <"$dir/moves.txt"
   for entry in "$dir"/* "$dir"/.[!.]* "$dir"/..?*; do
      { [ -e "$entry" ] || [ -L "$entry" ]; } || continue
      name=${entry##*/}
      case "$allowed" in
         *$'\n'"$name"$'\n'*) ;;
         *) skip_purge "$dir" "unexpected entry: $name"; return 1 ;;
      esac
   done
   if [ -e "$dir/complete" ] || [ -L "$dir/complete" ]; then
      [ -f "$dir/complete" ] && [ ! -L "$dir/complete" ] \
         || { skip_purge "$dir" "complete is not a regular file"; return 1; }
   fi
   return 0
}

# Reads the intent file $1 into I_NAME, I_DEV, I_INO, I_DEST and I_STAGE (the parent of I_DEST).
# Fails when it is unreadable, malformed, or not the intent of this layout (a destination that is not
# proof-archive/.pruning.XXXXXX/victim, such as the earlier .pruning-<name>, is refused).
parse_intent() {
   local file=$1 key val count=0 rel stage
   I_NAME='' I_DEV='' I_INO='' I_DEST='' I_STAGE=''
   [ -f "$file" ] && [ ! -L "$file" ] || return 1
   while IFS='=' read -r key val || [ -n "$key" ]; do
      case "$key" in
         name) I_NAME=$val ;;
         dev) I_DEV=$val ;;
         inode) I_INO=$val ;;
         dest) I_DEST=$val ;;
         *) return 1 ;;
      esac
      count=$((count + 1))
   done <"$file"
   [ "$count" -eq 4 ] || return 1
   [[ $I_NAME =~ $ARCHIVE_RE ]] || return 1
   [ "${file##*/}" = "$I_NAME.intent" ] || return 1
   # The destination: exactly victim in a direct .pruning.XXXXXX child of proof-archive/.
   rel=${I_DEST#"$ARCHIVES/"}
   [ "$rel" != "$I_DEST" ] || return 1
   stage=${rel%/victim}
   [ "$stage/victim" = "$rel" ] || return 1
   [[ $stage =~ $STAGE_RE ]] || return 1
   I_STAGE=$ARCHIVES/$stage
   [[ $I_DEV =~ ^[0-9]+$ && $I_INO =~ ^[0-9]+$ ]]
}

# 0 when the staging directory $1 holds exactly one entry, victim.
stage_holds_victim_only() {
   local entry
   { [ -e "$1/victim" ] || [ -L "$1/victim" ]; } || return 1
   for entry in "$1"/* "$1"/.[!.]* "$1"/..?*; do
      { [ -e "$entry" ] || [ -L "$entry" ]; } || continue
      [ "${entry##*/}" = victim ] || return 1
   done
}

# rm of one path, never following a link: GNU rm, else the BSD flags.
remove_tree() { # $1: absolute path
   case "$(rm --version 2>/dev/null || true)" in
      *GNU*) rm -rf --one-file-system --preserve-root=all -- "$1" ;;
      *) rm -rfx -- "$1" ;;
   esac
}

# Best effort rmdir of staging directories: removes only empty ones, never content; never fails.
release_stages() {
   [ "$#" -eq 0 ] || rmdir -- "$@" 2>/dev/null || true
}

# Finishes an interrupted deletion from its intent file $1, by the destination the intent RECORDS
# (never a name rebuilt from the archive name). Just before the deletion, the destination must still
# have the recorded device and inode, sit physically in its staging directory (a real directory, not
# a link) and be that directory's only entry; then the whole staging directory is removed.
finish_pruned() {
   local intent=$1 kib
   parse_intent "$intent" || { warn_purge "$intent" "unreadable or foreign intent"; return 1; }
   if [ -L "$I_STAGE" ] || [ ! -d "$I_STAGE" ] || [ "$(physical_path "$I_DEST")" != "$I_DEST" ] \
      || [ "$(devino "$I_DEST")" != "$I_DEV $I_INO" ] || ! stage_holds_victim_only "$I_STAGE"; then
      warn_purge "$I_DEST" "the recorded destination or its staging directory changed"; return 1
   fi
   kib=$(du -sk -- "$I_DEST" | awk '{print $1}') || { warn_purge "$I_DEST" "cannot measure it"; return 1; }
   remove_tree "$I_STAGE" || { warn_purge "$I_STAGE" "rm of $I_NAME failed (the next run finishes it)"; return 1; }
   rm -f -- "$intent" || { warn_purge "$intent" "cannot remove the intent"; return 1; }
   echo "prove_cold: deleted old proof archive $I_NAME ($kib KiB freed)"
}

# Deletes the archive $1 (a conforming direct child of proof-archive/) through the staging directory
# $2 that purge_archives created for it: intent, rename to $2/victim, checks, rm of $2.
prune_one() {
   local name=$1 dir=$ARCHIVES/$1 stage=$2 dest=$2/victim intent kib dv
   intent=$PRUNING/$name.intent
   kib=$(du -sk -- "$dir" | awk '{print $1}') || { warn_purge "$dir" "cannot measure it"; return 1; }
   dv=$(devino "$dir") || { warn_purge "$dir" "cannot stat it"; return 1; }
   if ! { printf 'name=%s\ndev=%s\ninode=%s\ndest=%s\n' "$name" "${dv% *}" "${dv#* }" "$dest" >"$intent.tmp" \
      && mv -f -- "$intent.tmp" "$intent"; }; then
      warn_purge "$intent" "cannot write the intent"; return 1
   fi
   if ! mv -- "$dir" "$dest"; then warn_purge "$dir" "rename to $dest failed"; return 1; fi
   if [ "$(devino "$dest")" != "$dv" ] || [ -e "$dir" ] || [ -L "$dir" ] \
      || [ "$(physical_path "$dest")" != "$dest" ] || ! stage_holds_victim_only "$stage"; then
      warn_purge "$dest" "device, inode or parent changed after the rename"; return 1
   fi
   remove_tree "$stage" || { warn_purge "$stage" "rm of $name failed (the next run finishes it)"; return 1; }
   rm -f -- "$intent" || { warn_purge "$intent" "cannot remove the intent"; return 1; }
   echo "prove_cold: deleted old proof archive $name ($kib KiB freed)"
}

# Retention: keeps the KEEP newest archives of proof-archive/ (this run's included) and deletes the
# others, or nothing when a doubt holds. Always returns 0.
purge_archives() {
   local CURRENT=${ARCHIVE##*/} dir name n total keep_n excess table point intent key smaller stage i
   local -a keys=() sorted=() victims=() drop=() drop_stages=() resume=() stages=()
   for dir in "$ARCHIVES"/*; do
      name=${dir##*/}
      [[ $name =~ $ARCHIVE_RE ]] || continue
      [ -d "$dir" ] && [ ! -L "$dir" ] || continue
      [ "$name" = "$CURRENT" ] && continue
      n=${name#*Z}
      n=${n#-}
      keys+=("$(printf '%s %06d %s' "${name:0:16}" "$((10#${n:-1}))" "$name")")
   done
   [ "${#keys[@]}" -gt 0 ] || return 0
   total=$(( ${#keys[@]} + 1 ))
   # KEEP is compared to the archive count by its digits, never by arithmetic: no overflow on a huge
   # value. KEEP >= the count of archives: nothing to delete.
   if [ "${#KEEP}" -gt "${#total}" ]; then return 0; fi
   if [ "${#KEEP}" -eq "${#total}" ]; then
      # Same length: the C-locale order of the two digit strings decides, no arithmetic on KEEP.
      smaller=$(printf '%s\n' "$KEEP" "$total" | LC_ALL=C sort | head -n 1)
      if [ "$smaller" = "$total" ]; then return 0; fi
   fi
   keep_n=$((10#$KEEP))
   excess=$(( ${#keys[@]} - keep_n + 1 ))
   [ "$excess" -gt 0 ] || return 0
   while IFS= read -r key; do
      sorted+=("${key##* }")
   done < <(printf '%s\n' "${keys[@]}" | LC_ALL=C sort)
   victims=("${sorted[@]:0:$excess}")

   # Doubts about the places: nothing is deleted this run.
   for dir in "$STATE" "$ARCHIVES"; do
      if open_to_others "$dir"; then skip_purge "$dir" "writable by its group or others"; return 0; fi
   done
   if ! table=$(mount_points); then skip_purge "$ARCHIVES" "mount table unreadable"; return 0; fi
   while IFS= read -r point; do
      case "$point" in
         "$ARCHIVES"|"$ARCHIVES"/*) skip_purge "$ARCHIVES" "a mount point is at or below it: $point"; return 0 ;;
      esac
   done <<<"$table"
   if [ -e "$PRUNING" ] || [ -L "$PRUNING" ]; then
      if [ -L "$PRUNING" ] || [ ! -d "$PRUNING" ]; then skip_purge "$PRUNING" "not a real directory"; return 0; fi
   fi

   # Interrupted deletions: an intent is finished only when its recorded destination has the recorded
   # device and inode and is the only entry of its staging directory; a destination that is gone only
   # loses its intent (and its staging directory, by rmdir, when that is empty).
   for intent in "$PRUNING"/*.intent; do
      { [ -e "$intent" ] || [ -L "$intent" ]; } || continue
      if ! parse_intent "$intent"; then skip_purge "$intent" "unreadable or foreign intent"; return 0; fi
      if [ -e "$I_DEST" ] || [ -L "$I_DEST" ]; then
         if [ "$(devino "$I_DEST")" != "$I_DEV $I_INO" ]; then
            skip_purge "$I_DEST" "device and inode differ from its intent"; return 0
         fi
         if [ -L "$I_STAGE" ] || [ ! -d "$I_STAGE" ] || ! stage_holds_victim_only "$I_STAGE"; then
            skip_purge "$I_STAGE" "the staging directory of an intent is not exactly its victim"; return 0
         fi
         resume+=("$intent")
      else
         drop+=("$intent")
         drop_stages+=("$I_STAGE")
      fi
   done

   # Every victim is checked before the first deletion: all or nothing.
   for name in "${victims[@]}"; do
      archive_ok "$ARCHIVES/$name" || return 0
   done

   if ! { mkdir -p "$PRUNING" && chmod 700 "$PRUNING"; }; then
      warn_purge "$PRUNING" "cannot create the pruning directory"; return 0
   fi
   # One fresh private staging directory per victim, all created before the first deletion: a failed
   # mktemp (or a name not of the recorded shape) deletes nothing; the empty ones made are rmdir'ed.
   for name in "${victims[@]}"; do
      if ! stage=$(mktemp -d "$ARCHIVES/.pruning.XXXXXX") \
         || [ "${stage%/*}" != "$ARCHIVES" ] || ! [[ ${stage##*/} =~ $STAGE_RE ]]; then
         [ -z "${stage:-}" ] || stages+=("$stage")
         release_stages ${stages[@]+"${stages[@]}"}
         skip_purge "$ARCHIVES" "cannot create a staging directory"; return 0
      fi
      stages+=("$stage")
   done
   if [ "${#drop[@]}" -gt 0 ]; then
      for ((i = 0; i < ${#drop[@]}; i++)); do
         rm -f -- "${drop[i]}" || { warn_purge "${drop[i]}" "cannot remove"; release_stages "${stages[@]}"; return 0; }
         release_stages "${drop_stages[i]}"
      done
   fi
   if [ "${#resume[@]}" -gt 0 ]; then
      for intent in "${resume[@]}"; do
         finish_pruned "$intent" || { release_stages "${stages[@]}"; return 0; }
      done
   fi
   for ((i = 0; i < ${#victims[@]}; i++)); do
      prune_one "${victims[i]}" "${stages[i]}" || { release_stages "${stages[@]:i}"; return 0; }
   done
   return 0
}

# One archive per launch: a UTC timestamp, with a numeric suffix when the same second is taken.
TS=$(date -u +%Y%m%dT%H%M%SZ)
mkdir -p "$ARCHIVES" || die_move "cannot create $ARCHIVES (nothing was moved)"
ARCHIVE="$ARCHIVES/$TS"
suffix=1
until mkdir "$ARCHIVE" 2>/dev/null; do
   suffix=$((suffix + 1))
   [ "$suffix" -le 100 ] || die_move "cannot create an archive directory under $ARCHIVES (nothing was moved)"
   ARCHIVE="$ARCHIVES/$TS-$suffix"
done
MOVES="$ARCHIVE/moves.txt"
: >"$MOVES" || die_move "cannot write $MOVES (nothing was moved)"

for ((index = 0; index < ${#SOURCES[@]}; index++)); do
   src=${SOURCES[index]}
   dst="$ARCHIVE/$(printf '%02d' "$((index + 1))")-$(printf '%s' "${src#"$ROOT"/}" | tr '/' '_')"
   if ! mv -- "$src" "$dst"; then
      die_move "mv failed: $src -> $dst (the moves already done are listed in $MOVES)"
   fi
   printf '%s\t%s\n' "$src" "$dst" >>"$MOVES"
   echo "prove_cold: moved ${src#"$ROOT"/} -> $dst"
done

: >"$ARCHIVE/complete" || die_move "cannot write the end marker $ARCHIVE/complete (no old archive was deleted)"
echo "prove_cold: archive $ARCHIVE (${#SOURCES[@]} source(s))"

purge_archives

mkdir -p "$CACHE_ROOT" || die_move "cannot recreate the empty cache root $CACHE_ROOT"

cd "$ROOT"
export PROOF_CACHE=off PROOF_CACHE_DIR="$CACHE_ROOT"
echo "prove_cold: proving from a cold start (PROOF_CACHE=off, captures under $CACHE_ROOT)"
exec "$SCRIPT_DIR/prove.sh" ${@+"$@"}
