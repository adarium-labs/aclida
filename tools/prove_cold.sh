#!/usr/bin/env bash
# prove_cold.sh - the `prove` gate step: archive the proof caches, then prove from a cold start.
#
#   tools/prove_cold.sh [-- ARGS...]    the step command of tools/gate_steps.txt is `-- -k`
#   tools/prove_cold.sh --help
#
# Run by the gate drivers only (tools/remote_gate.sh, tools/local_gate.sh) as the command of the
# `prove` step; they set REMOTE_GATE_STATE to the step state dir, outside the worktree. The step
# never reuses a VC cache or a GNATprove result tree left by an earlier run:
#
#   1. Archive, by `mv` (never rm), the proof cache root (.proof-cache, or
#      PROOF_CACHE_DIR when it is set) and the GNATprove result tree of each proved crate
#      (libs/<crate>/obj/gnatprove, see prove_proof_dir in tools/prove_lib.sh), into
#      $REMOTE_GATE_STATE/proof-archive/<UTC AAAAMMJJTHHMMSSZ>/. The directory gets moves.txt, one
#      line per move: <source><TAB><archived path>. Every source is checked first: it must resolve
#      inside the worktree and must not be a symbolic link, else nothing is moved.
#   2. Recreate an empty cache root, then run tools/prove.sh ARGS with PROOF_CACHE=off and
#      PROOF_CACHE_DIR set to that root. PROOF_CACHE=off only skips the --memcached-server option
#      (prove.sh crate_switches and the dependency path); the captures tools/prove_diff.sh reads
#      (last-run.txt) are still published, and they are the new ones.
#
# Retention, after step 1 and before step 2: only the REMOTE_GATE_PROOF_ARCHIVES_KEEP newest archives
# of $REMOTE_GATE_STATE/proof-archive/ stay (default 2, this run's archive included). The older ones
# are moved to the trash with `trash`; nothing else under proof-archive/ is touched. Newest is by
# name: the UTC timestamp, then the -N suffix as a number, never by mtime. Only direct sub-directories
# named like an archive are candidates. If `trash` is not installed, nothing is removed and a warning
# is printed; a failed `trash` is reported too. Neither changes the RC of the step. It runs here, in
# this one script, so the local and the remote gate apply the same rule.
#
# Unchanged on purpose: the proof budget (no --steps, timeout or Proof_Switches change) and the
# baselines. A --resume that reuses a finished `prove` result never runs this script, so it
# archives nothing and prunes nothing. Local `gmake prove` and `tools/prove.sh` used directly stay
# incremental.
#
# Exit codes
#   1  a mkdir or mv failed: the proof did not start; moves.txt lists the moves already done
#   2  refusal before any move: REMOTE_GATE_STATE unset, not a directory, or inside the worktree;
#      PROOF_CACHE_DIR relative; REMOTE_GATE_PROOF_ARCHIVES_KEEP not a positive integer (0 is
#      refused: it does not mean "keep nothing"); a source that is a symbolic link or resolves
#      outside the worktree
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

[ -n "${REMOTE_GATE_STATE:-}" ] \
   || die_refused "REMOTE_GATE_STATE is not set: run the step through tools/remote_gate.sh or tools/local_gate.sh"
[ -d "$REMOTE_GATE_STATE" ] || die_refused "REMOTE_GATE_STATE is not a directory: $REMOTE_GATE_STATE"
STATE=$(cd "$REMOTE_GATE_STATE" && pwd -P)
case "$STATE/" in
   "$ROOT/"*) die_refused "REMOTE_GATE_STATE is inside the worktree ($STATE): the archive must stay outside it" ;;
esac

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

# One archive per launch: a UTC timestamp, with a numeric suffix when the same second is taken.
TS=$(date -u +%Y%m%dT%H%M%SZ)
ARCHIVES="$STATE/proof-archive"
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

# Keeps the KEEP newest archives of $ARCHIVES and moves the older ones to the trash. Newest is by
# name (UTC timestamp, then the -N suffix as a number, so -10 is newer than -9). Only direct
# sub-directories named like an archive are candidates. This run's archive is always kept, even if the
# clock went back. Always returns 0: a missing or failing `trash` is reported, never fatal, never
# replaced by rm.
prune_archives() {
   local dir name n line excess current
   local re='^[0-9]{8}T[0-9]{6}Z(-[0-9]+)?$'
   local -a others=() doomed=()
   current=${ARCHIVE##*/}
   for dir in "$ARCHIVES"/*; do
      name=${dir##*/}
      [ -d "$dir" ] && [ ! -L "$dir" ] || continue
      [[ $name =~ $re ]] || continue
      [ "$name" = "$current" ] && continue
      n=${name#*Z}
      n=${n#-}
      others+=("$(printf '%s %06d %s' "${name:0:16}" "$((10#${n:-1}))" "$name")")
   done
   excess=$(( ${#others[@]} - (KEEP - 1) ))
   [ "$excess" -gt 0 ] || return 0
   while IFS= read -r line; do
      doomed+=("${line##* }")
   done < <(printf '%s\n' "${others[@]}" | LC_ALL=C sort | head -n "$excess")
   if ! command -v trash >/dev/null 2>&1; then
      echo "prove_cold: WARNING: trash is not installed: ${#doomed[@]} old proof archive(s) kept under" \
         "$ARCHIVES (nothing deleted)" >&2
      return 0
   fi
   for name in "${doomed[@]}"; do
      if trash "$ARCHIVES/$name"; then
         echo "prove_cold: trashed old proof archive $name"
      else
         echo "prove_cold: WARNING: trash failed for $ARCHIVES/$name (kept; the step result is unchanged)" >&2
      fi
   done
   return 0
}

echo "prove_cold: archive $ARCHIVE (${#SOURCES[@]} source(s))"
for ((index = 0; index < ${#SOURCES[@]}; index++)); do
   src=${SOURCES[index]}
   dst="$ARCHIVE/$(printf '%02d' "$((index + 1))")-$(printf '%s' "${src#"$ROOT"/}" | tr '/' '_')"
   if ! mv -- "$src" "$dst"; then
      die_move "mv failed: $src -> $dst (the moves already done are listed in $MOVES)"
   fi
   printf '%s\t%s\n' "$src" "$dst" >>"$MOVES"
   echo "prove_cold: moved ${src#"$ROOT"/} -> $dst"
done

prune_archives

mkdir -p "$CACHE_ROOT" || die_move "cannot recreate the empty cache root $CACHE_ROOT"

cd "$ROOT"
export PROOF_CACHE=off PROOF_CACHE_DIR="$CACHE_ROOT"
echo "prove_cold: proving from a cold start (PROOF_CACHE=off, captures under $CACHE_ROOT)"
exec "$SCRIPT_DIR/prove.sh" ${@+"$@"}
