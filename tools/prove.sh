#!/usr/bin/env bash
# prove.sh
# Run GNATprove over the Aclida crates, one crate at a time, on their own
# sources only (KI-039), incrementally.
#
# Each library is proved with --no-subprojects: the units of the crate are
# analysed, its dependencies are read for their contracts but not proved.
# Third-party code in the closure (anystrings) is not
# SPARK-legal and is not ours to prove; proving the whole closure from
# libs/cli stops on it.
#
# Usage:
#   tools/prove.sh                   prove every crate below, in dependency
#                                    order
#   tools/prove.sh CRATE...          prove only these crates (directory names
#                                    under libs/, e.g. style cli)
#   tools/prove.sh --unit FILE [CRATE]
#                                    prove the units of FILE only (FILE is a
#                                    .ads or .adb; CRATE is inferred from the
#                                    path when omitted); exit status per the
#                                    partial rule below
#   tools/prove.sh --subp FILE:LINE [CRATE]
#                                    prove the subprogram declared at FILE:LINE
#                                    (same exit status rule)
#   tools/prove.sh --changed [BASE]  prove the units that differ from BASE
#                                    (default origin/main, working tree
#                                    included) and the crates they belong to
#                                    (same exit status rule)
#   tools/prove.sh -- ARGS...        pass ARGS to gnatprove (e.g. --mode=check)
#
# Incremental by default. Nothing here passes --clean: the per-crate proof
# directory under obj/ and the VC cache under .proof-cache/ are kept between
# runs, so a re-run with nothing changed replays the previous admitted results. Pass
# `-- --clean` explicitly to reset one crate's obj/ (it exits before
# analysing); the VC cache is kept, and its admitted entries still answer the
# unchanged units. A crate's dependencies keep their own obj trees, so clean
# ONE crate at a time.
#
# The VC cache is gnatprove's file-backed memcached replacement
# (--memcached-server=file:DIR, gnatprove 15.1 and 16.1.0) rooted OUTSIDE obj/, so it
# survives --clean and can be restored in CI: .proof-cache/<versions>/<crate>/vc/<generation>/.
# The generation (prove_generation, prove_lib.sh) names the prover toolchain and the
# --memlimit of the run: a VC is replayed only to the toolchain and limit that proved it.
#
# Admission (prove_lib.sh, PROVE_CACHE_FORMS). An entry is kept only when its whole content is
# one of four exact, ordered forms (nothing else, but trailing empty lines): z3 `unsat` then one
# complete statistics block; z3 pattern warnings then that form; cvc5 `unsat`, its get-info error
# line, then statistics lines; alt-ergo `Valid` line then `unsat`. JSON, a second answer (a model
# error), sat, unknown, timeout, crash text and truncated output are refused. A form is one awk
# predicate; adding a form is one change.
#
# Scrub. Every gnatprove invocation that gets --memcached-server=file:DIR (the crate, and each
# dependency it proves first) runs between two prove_cache_scrub DIR calls: the entries of
# DIR the admission rule refuses are deleted before the run (pre-scrub) and after it
# (post-scrub). The counts go to the run output, one line per scrub. The lock
# <crate cache>/vc/.lock (flock, fd 9; never a hex name) is held from the pre-scrub to the
# post-scrub, so two runs on one worktree cannot interleave on a generation. A failed
# pre-scrub runs that invocation without --memcached-server and prints `VC cache scrub failed
# for <crate>; running without the VC cache`; a failed post-scrub is a warning. A
# --memcached-server given by the user (after `--`) is the user's: it is not scrubbed.
#
# Residual risk, accepted (A-Cache-Q1): inside ONE gnatprove invocation, two obligations with
# byte-identical input share a key. A refused answer written for the first can then be
# replayed to the second before the post-scrub. That is a transient false RED confined to that
# run, never a false green; the next run's pre-scrub removes the entry.
# Residual risk of the cvc5 form (A-Cache-Q2): nothing marks the end of its statistics, so an
# output cut after its complete `unsat` answer is admitted; the replayed verdict is that `unsat`.
#
# Each
# run's raw output is captured next to it for tools/prove_diff.sh:
#   <crate>/last-run.txt          the capture of the last FULL run; a full run
#                                 replaces it and clears the partial captures;
#   <crate>/partial/<mode>-<sum>.txt
#                                 one capture per partial selection (--unit,
#                                 --subp, --changed); a re-run of the same
#                                 selection replaces its own file only;
#   <crate>/failed                written by a run that did not analyse; cleared
#                                 only by a full run that analyses.
# Every run of a crate, its dependencies' runs included, removes what it
# replaces before it starts, so a failed run leaves no capture to be mistaken
# for a result. A `-- --clean` run leaves the captures as they are.
#
# GNATprove comes from the crate's Alire environment (`alr exec`). Its report
# per crate is obj/gnatprove/gnatprove.out (path given by the project's Object_Dir).
#
# Results are read ONLY from that directory: prove_proof_dir (prove_lib.sh)
# derives it from the crate's Object_Dir, and nothing searches obj/. A missing
# directory, or a gnatprove.out not newer than the run start, fails the run
# (exit 1, message on stderr), so a stale tree can produce neither a false red
# nor a false green. The Makefile readers use tools/prove_proof_dir.sh, the same
# derivation.
#
# Known: libs/cli does not pass yet (SPARK legality errors in several units,
# KI-039); the other crates do.
#
# Environment:
#   PROOF_CACHE_DIR   VC cache and capture root (default .proof-cache at the
#                     repository root; git-ignored). PROOF_CACHE=off disables
#                     the cache.
#   PROOF_CACHE       on (default), off, or refresh: on, after emptying the
#                     current generation (vc/<generation>/) of each crate named
#                     on the command line (a bare run: every crate). Dependencies,
#                     other generations and other checkouts are kept. refresh
#                     refuses (exit 2) a cache root not PHYSICALLY inside the
#                     repository (existing or not; `..`, symlinks), and refuses
#                     (exit 1) when the crate's vc/ exists but its flock cannot be
#                     taken. Any other value exits 2. `-- --clean` keeps the cache.
#   PROOF_JOBS        gnatprove -j level (default 0 = every core). A -j in
#                     `-- ARGS` wins.
#
# Exit codes:
#   0  every requested crate was analysed without error and, for a partial
#      selection (--unit, --subp, --changed), the selected units have no finding;
#   1  a crate failed or was not analysed, or a partial selection has at least
#      one finding, even one tools/proof_baseline/ already records (the run
#      then also prints whether those findings are the known ones or NEW; the
#      verdict on the baseline is tools/prove_diff.sh's);
#   2  invalid invocation.
# A full run (no selection) ignores its findings for the exit status, as ever:
# its verdict is tools/prove_diff.sh's. `make prove-unit` reports a failed
# recipe as 2, whatever prove.sh returned.
#
# Last line of the summary (the exit status is NOT changed by it):
#   all proved: <crates>       at least one crate was analysed and none has a finding;
#   analysis complete: ...     a crate has findings (its counts; see the lines above);
#   no analysis: <reason>      no crate was analysed, so nothing is claimed as proved:
#                              `-- --clean` (clean only, exit 0), or a --changed set whose
#                              changes touch no Ada source of a crate (tests only, say;
#                              nothing to prove, exit 0). A partial selection that is not
#                              analysed fails instead (exit 1, see above).

set -uo pipefail
#  Byte-wise collation: the baselines are sorted by the script that writes
#  them and read by comm(1) on another machine (macOS vs a C-locale CI runner),
#  so the order must not depend on the locale.
LC_ALL=C
export LC_ALL

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# shellcheck source=tools/prove_lib.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/prove_lib.sh"
# shellcheck source=tools/prove_findings.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/prove_findings.sh"

#  Dependency order (PROVE_CRATES in prove_lib.sh), one name per crate.
ALL_CRATES=("${PROVE_CRATES[@]}")

#  Project file of a crate (empty for an unknown crate).
project_of() {
   case "$1" in
      common) echo aclida_common.gpr ;;
      style) echo aclida_style.gpr ;;
      reflow) echo aclida_reflow.gpr ;;
      layout) echo aclida_layout.gpr ;;
      aclida_terminal) echo aclida_terminal.gpr ;;
      docgen) echo aclida_docgen.gpr ;;
      cli) echo aclida_cli.gpr ;;
   esac
}

is_crate() { [ -n "$(project_of "$1")" ]; }

usage() {
   sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die_usage() {
   echo "prove.sh: $*" >&2
   exit 2
}

#  Absolute path of an existing file, or empty.
absolute_file() {
   [ -f "$1" ] || return 0
   (cd "$(dirname "$1")" && printf '%s/%s\n' "$(pwd)" "$(basename "$1")")
}

#  Crate a source file belongs to, by its `libs/<crate>/` path segment.
crate_of_path() {
   local path="$1" crate
   case "$path" in
      "$REPO_ROOT"/libs/*) ;;
      *) return 0 ;;
   esac
   path="${path#"$REPO_ROOT"/libs/}"
   crate="${path%%/*}"
   if is_crate "$crate"; then echo "$crate"; fi
}

# ---------------------------------------------------------------------------
#  Scratch
# ---------------------------------------------------------------------------

#  Everything transient: the changed-file list, per-crate `-u` unit lists, the
#  project source cache, and the staged capture. Removed on exit.
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/aclida-prove.XXXXXX")" ||
   die_usage "cannot create a temporary directory"
trap 'rm -rf "$SCRATCH"' EXIT
SOURCES_DIR="$SCRATCH/sources"
UNITS_FILE="$SCRATCH/units"
CHANGED_FILE="$SCRATCH/changed"
mkdir -p "$SOURCES_DIR"

# ---------------------------------------------------------------------------
#  Argument parsing
# ---------------------------------------------------------------------------

MODE=full            # full | unit | subp | changed
CRATES=()
PROVE_ARGS=()
UNIT=""
SUBP=""
BASE=""

while [ $# -gt 0 ]; do
   case "$1" in
      --)
         shift
         PROVE_ARGS=("$@")
         break
         ;;
      -h | --help)
         usage
         exit 0
         ;;
      --unit)
         [ $# -ge 2 ] || die_usage "--unit needs a file argument"
         [ "$MODE" = full ] || die_usage "--unit, --subp and --changed are exclusive"
         MODE=unit
         UNIT="$2"
         shift 2
         ;;
      --subp)
         [ $# -ge 2 ] || die_usage "--subp needs a FILE:LINE argument"
         [ "$MODE" = full ] || die_usage "--unit, --subp and --changed are exclusive"
         MODE=subp
         SUBP="$2"
         shift 2
         ;;
      --changed)
         [ "$MODE" = full ] || die_usage "--unit, --subp and --changed are exclusive"
         MODE=changed
         shift
         #  An optional BASE that is not itself a crate name.
         if [ $# -gt 0 ] && ! is_crate "$1" && [ "${1#--}" = "$1" ]; then
            BASE="$1"
            shift
         fi
         ;;
      -*)
         die_usage "unknown option '$1' (see --help)"
         ;;
      *)
         is_crate "$1" || die_usage "unknown crate '$1' (known: ${ALL_CRATES[*]})"
         CRATES+=("$1")
         shift
         ;;
   esac
done

# ---------------------------------------------------------------------------
#  Mode-specific crates and per-crate gnatprove switches
# ---------------------------------------------------------------------------

#  The cache layout and the prover identity come from tools/prove_lib.sh, so
#  that tools/prove_diff.sh reads exactly the directory this script writes.

#  Where a crate's VC cache and capture live, under the shared root.
cache_dir_of() {
   prove_cache_dir "$REPO_ROOT" "$1"
}

#  PROOF_CACHE: on (default), off, or refresh (on, after emptying the current generation of the
#  crates this run proves directly). Anything else is an invalid invocation.
case "${PROOF_CACHE:-on}" in
   on | off) PROOF_CACHE_MODE="${PROOF_CACHE:-on}" ;;
   refresh) PROOF_CACHE_MODE=refresh ;;
   *) die_usage "PROOF_CACHE must be on, off or refresh (got '$PROOF_CACHE')" ;;
esac
#  refresh deletes: it never does so in a root that another checkout may share. The cache root
#  (PROOF_CACHE_DIR, or the default .proof-cache) is checked PHYSICALLY before any refresh work,
#  existing or not (prove_physical_under): strictly below the physical repository root, with no
#  `.`/`..`/empty component after its existing part and no symlink met inside the repository.
#  The run then uses that physical form, so every later path is built from the validated one.
if [ "$PROOF_CACHE_MODE" = refresh ]; then
   refresh_root="$(prove_cache_root "$REPO_ROOT")"
   PROOF_CACHE_DIR="$(prove_physical_under "$REPO_ROOT" "$refresh_root")" ||
      die_usage "PROOF_CACHE=refresh refuses PROOF_CACHE_DIR outside the repository or through a symlink" \
         "($refresh_root)"
   export PROOF_CACHE_DIR
fi

#  The --memlimit value of this run (`default` when the arguments set none): part of the
#  generation, because a VC proved under one memory limit is not the VC of another.
memlimit_of_args() {
   local value=default take=0 arg
   for arg in ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"}; do
      if [ "$take" -eq 1 ]; then
         value="$arg"
         take=0
         continue
      fi
      case "$arg" in
         --memlimit=*) value="${arg#--memlimit=}" ;;
         --memlimit) take=1 ;;
      esac
   done
   printf '%s\n' "$value"
}

#  The VC generation of this invocation, computed once (prove_generation): the first caller
#  stores it in SCRATCH, and a failed fingerprint is reported once, then the run is uncached.
#  Prints the generation, or nothing (status 1) when the run is uncached.
cache_generation() {
   local memo="$SCRATCH/generation" what
   if [ ! -f "$memo" ] && [ ! -f "$memo.fail" ]; then
      if prove_generation "$REPO_ROOT" "$(memlimit_of_args)" >"$memo.tmp" 2>"$SCRATCH/fingerprint.what" &&
         mv "$memo.tmp" "$memo"; then
         :
      else
         rm -f "$memo.tmp"
         : >"$memo.fail"
         what="$(cat "$SCRATCH/fingerprint.what")"
         printf 'prove.sh: cannot fingerprint the prover toolchain (%s); running without the VC cache\n' \
            "${what:-unknown}" >&2
      fi
   fi
   [ -f "$memo" ] && cat "$memo"
}

#  Directory of a crate's VC cache for the current generation: <crate cache>/vc/<generation>.
#  Prints nothing (status 1) when the run is uncached.
vc_dir_of() {
   local gen
   gen="$(cache_generation)" && [ -n "$gen" ] || return 1
   printf '%s/vc/%s\n' "$(cache_dir_of "$1")" "$gen"
}

#  PROOF_CACHE=refresh: empty the current generation of each crate the run proves directly, not
#  its dependencies nor other generations, before anything is proved. The directory is renamed
#  first and removed after, so the name is free at once and only the renamed path is deleted.
#  PROOF_CACHE=refresh may delete a crate's generation only when the path names exactly that
#  directory: <crate cache>/vc/<p<policy>-<16 hex>>, and its physical form (prove_physical_under:
#  under the physical repository root, no symlink inside the repository, no `.`/`..` component in
#  its absent part) is the path itself. The cache root was made physical at start-up, so any
#  difference means a component changed or is not a plain name. Status 1 otherwise.
#  Arguments: CRATE VC.
refresh_target_ok() {
   local crate="$1" vc="$2" name phys
   name="${vc##*/}"
   [[ "$name" =~ ^p[0-9]+-[0-9a-f]{16}$ ]] || return 1
   [ "$vc" = "$(cache_dir_of "$crate")/vc/$name" ] || return 1
   phys="$(prove_physical_under "$REPO_ROOT" "$vc")" && [ "$phys" = "$vc" ]
}

#  The deletion itself, run with the crate's VC lock held. The path checked by refresh_target_ok may
#  have changed since, so everything is checked again from a pinned directory: cd -P into the
#  parent of the generation, require that its physical path is exactly that parent (a physical
#  path, refresh_target_ok; so a component swapped for a symlink, outside or inside the
#  repository, is refused), then name the generation and the staged copy by RELATIVE names only.
#  The generation is renamed to victim inside a fresh private staging directory that mktemp -d
#  creates there (.refresh.XXXXXX, mode 0700; never a computed name that may already exist), then
#  that directory is removed. A failed mktemp exits before any mv: nothing is deleted.
#  Trust model: a same-UID process that tampers with the stage between the mv and the rm is out of
#  scope (the stage is 0700 and the VC lock is held).
#  Status 0: emptied. 4: nothing to empty. Anything else: refused or failed.
#  Test seam: PROVE_REFRESH_RACE_HOOK, an executable run before the pin; unset, it does nothing.
#  Arguments: VC.
refresh_pinned() {
   local vc="$1" gen="${1##*/}" parent="${1%/*}"
   [ -z "${PROVE_REFRESH_RACE_HOOK:-}" ] || "$PROVE_REFRESH_RACE_HOOK" || return 1
   (
      cd -P -- "$parent" 2>/dev/null || exit 1
      [ "$(pwd -P)" = "$parent" ] || exit 1
      [[ "$gen" =~ ^p[0-9]+-[0-9a-f]{16}$ ]] || exit 1
      [ ! -L "$gen" ] || exit 1
      [ -e "$gen" ] || exit 4
      [ -d "$gen" ] || exit 1
      stage="$(mktemp -d ".refresh.XXXXXX")" || exit 1
      mv -- "$gen" "$stage/victim" || { rmdir -- "$stage"; exit 1; }
      rm -rf -- "$stage"
   )
}

refresh_cache() {
   local crate vc parent status
   #  Every target is checked before anything is deleted: one refused path refuses the whole run.
   for crate in "${CRATES[@]}"; do
      vc="$(vc_dir_of "$crate")" || continue
      refresh_target_ok "$crate" "$vc" ||
         die_usage "PROOF_CACHE=refresh refuses a symlink in the cache path or a path outside the repository ($vc)"
   done
   for crate in "${CRATES[@]}"; do
      vc="$(vc_dir_of "$crate")" || continue
      parent="$(dirname "$vc")"
      #  The lock of the VC directory is the one a proof run holds, so a generation a live run uses
      #  is never deleted under it. Nothing to empty when the directory does not exist.
      [ -d "$parent" ] || continue
      #  Test seam: PROVE_REFRESH_LOCK_HOOK, an executable run before the lock; unset, nothing.
      [ -z "${PROVE_REFRESH_LOCK_HOOK:-}" ] || "$PROVE_REFRESH_LOCK_HOOK" || exit 1
      #  The lock is opened from the pinned physical vc/ (refresh_target_ok made it physical).
      if ! vc_lock_take "$parent/.lock" "$parent"; then
         echo "prove.sh: cannot lock the VC cache of $crate; refresh refused (nothing is proved)" >&2
         exit 1
      fi
      refresh_pinned "$vc"
      status=$?
      exec 9>&-
      case "$status" in
         0) echo "refresh: $crate: emptied $vc" ;;
         4) ;;
         *)
            echo "prove.sh: cannot refresh $vc: the path changed or the removal failed (nothing is proved)" >&2
            exit 1
            ;;
      esac
   done
}

#  VC cache guard around ONE gnatprove invocation (see the header, "VC cache admission"). The
#  lock of the crate's VC directory (<crate cache>/vc/.lock, never a hex name) is held on fd 9
#  from vc_guard_enter to vc_guard_leave, so two runs on one worktree cannot interleave on the
#  same generation. Scrub = prove_cache_scrub (prove_lib.sh): entries the admission rule refuses
#  are deleted, so gnatprove never replays them.
#  vc_guard_enter CRATE VCDIR: lock, then scrub VCDIR before the invocation. Status 0: the
#  invocation may use --memcached-server=file:VCDIR. Status 1: nothing is held, and the
#  invocation must run WITHOUT the VC cache (the message is printed here).
#  vc_lock_take LOCKFILE: exclusive lock on fd 9, blocking. Status 1 when no lock is held (no
#  flock, an unwritable lock file, or flock refusing): fd 9 is then closed, so the caller never
#  runs as if it held the lock.
#  vc_lock_take LOCKFILE PIN: same, but the lock file is created and opened from inside PIN, a
#  physical directory, by its relative name, after `pwd -P` is checked to be exactly PIN: a PIN
#  swapped for a symlink makes no file anywhere (status 1). The working directory is restored.
vc_lock_take() {
   local lock="$1" pin="${2:-}" here="$PWD" opened=1
   command -v flock >/dev/null 2>&1 || return 1
   if [ -z "$pin" ]; then
      ( : >>"$lock" ) 2>/dev/null && exec 9>>"$lock" && opened=0
   elif cd -P -- "$pin" 2>/dev/null; then
      [ "$(pwd -P)" = "$pin" ] && ( : >>"${lock##*/}" ) 2>/dev/null && exec 9>>"${lock##*/}" && opened=0
      if ! cd -- "$here"; then
         [ "$opened" -eq 0 ] && exec 9>&-
         return 1
      fi
   fi
   [ "$opened" -eq 0 ] || return 1
   if ! flock -x 9; then
      exec 9>&-
      return 1
   fi
}

vc_guard_enter() {
   local crate="$1" vc="$2" counts
   if ! vc_lock_take "$(dirname "$vc")/.lock"; then
      echo "prove.sh: cannot lock the VC cache of $crate; running without the VC cache" >&2
      return 1
   fi
   if counts="$(prove_cache_scrub "$vc")"; then
      echo "prove.sh: $crate: pre-scrub removed ${counts#scrubbed }"
      return 0
   fi
   exec 9>&-
   echo "prove.sh: VC cache scrub failed for $crate; running without the VC cache" >&2
   return 1
}

#  The post-scrub of vc_guard_enter's invocation, then the lock is released. A failure is a
#  warning only: the exit status of the run does not change.
vc_guard_leave() {
   local crate="$1" vc="$2" counts
   if counts="$(prove_cache_scrub "$vc")"; then
      echo "prove.sh: $crate: post-scrub removed ${counts#scrubbed }"
   else
      echo "prove.sh: $crate: post-scrub failed; a refused answer may stay until the next run" >&2
   fi
   exec 9>&-
}
SCOPE=full

#  Identity of a partial selection of a crate: its mode, the --subp target and the units it
#  analyses. Two runs with the same selection share one capture file; different selections
#  never replace each other.
selection_key() {
   printf '%s\n%s\n%s\n' "$MODE" "${SUBP-}" "$(crate_units "$1")" | cksum | awk '{print $1}'
}

#  Where the capture of a run of CRATE with SCOPE is published (see the header).
capture_target() {
   if [ "$2" = full ]; then
      prove_capture_file "$REPO_ROOT" "$1"
   else
      printf '%s/%s-%s.txt\n' "$(prove_partial_dir "$REPO_ROOT" "$1")" "$MODE" "$(selection_key "$1")"
   fi
}

#  Publish the capture of one run in ONE atomic step: the `#key=value` metadata and the log
#  travel together, staged in the target's own directory so the rename stays on one
#  filesystem. Sets CAPTURE. Args: CRATE SCOPE LOG META.
publish_capture() {
   local target dir staged
   target="$(capture_target "$1" "$2")" || return 1
   dir="$(dirname "$target")"
   mkdir -p "$dir" || return 1
   staged="$(mktemp "$dir/.capture.XXXXXX")" || return 1
   if { printf '#prove-capture=1\n'; sed 's/^/#/' "$4"; cat "$3"; } >"$staged" &&
      mv -f "$staged" "$target"; then
      CAPTURE="$target"
      return 0
   fi
   rm -f "$staged"
   return 1
}

#  The crate is marked as not trusted: a run of it did not analyse (see prove_failed_marker).
mark_failed() {
   local marker
   marker="$(prove_failed_marker "$REPO_ROOT" "$1")"
   mkdir -p "$(dirname "$marker")" 2>/dev/null && : >"$marker"
}

#  Record one run of CRATE (SCOPE full|partial) once it has finished. Sets ANALYSED and CAPTURE.
#  A run that analysed (and left a fresh proof directory) publishes its capture, and a full
#  run clears the failed marker; any other run marks the crate as failed, unless it is a
#  `--clean` run, which analyses nothing by design. Args: CRATE SCOPE LOG META START.
record_run() {
   local crate="$1" scope="$2" log="$3" meta="$4" start="$5" dir
   ANALYSED=0
   CAPTURE="-"
   if grep -q 'no checks generated' "$log" 2>/dev/null; then
      ANALYSED=0
   elif grep -q 'Phase 3 of 3' "$log" 2>/dev/null; then
      ANALYSED=1
   fi
   #  Every analysed run must have left a fresh result tree in the crate's proof directory.
   if [ "$ANALYSED" -eq 1 ]; then
      if dir="$(prove_require_proof_dir "$REPO_ROOT" "$crate" "$start")"; then
         PROOF_DIR="$dir"
      else
         ANALYSED=0
         echo "prove.sh: $crate: no fresh proof directory" >&2
      fi
   fi
   #  The -u restriction is the whole point of a partial run: check it before anything is
   #  published, so a broken restriction can never become a passing capture.
   if [ "$ANALYSED" -eq 1 ] && [ "$scope" = partial ]; then
      verify_scope "$crate" "$start"
   fi
   if [ "$ANALYSED" -eq 1 ] && publish_capture "$crate" "$scope" "$log" "$meta"; then
      [ "$scope" = full ] && rm -f "$(prove_failed_marker "$REPO_ROOT" "$crate")"
   else
      ANALYSED=0
      if ! has_arg --clean; then mark_failed "$crate"; fi
   fi
}

case "$MODE" in
   unit)
      UNIT="$(absolute_file "$UNIT")"
      [ -n "$UNIT" ] || die_usage "--unit: '$UNIT' is not a file"
      case "$UNIT" in
         *.ads | *.adb) ;;
         *) die_usage "--unit: '$UNIT' is not an Ada source (.ads or .adb)" ;;
      esac
      unit_crate="$(crate_of_path "$UNIT")"
      [ -n "$unit_crate" ] || die_usage "--unit: '$UNIT' is not under libs/<crate>/"
      if [ ${#CRATES[@]} -eq 0 ]; then
         CRATES=("$unit_crate")
      elif [ "${CRATES[0]}" != "$unit_crate" ]; then
         die_usage "--unit: '$UNIT' belongs to crate '$unit_crate', not '${CRATES[0]}'"
      fi
      SCOPE=partial
      ;;
   subp)
      case "$SUBP" in
         *:*[0-9] | *:*[0-9][0-9]*) ;;
         *) die_usage "--subp: expected FILE:LINE, got '$SUBP'" ;;
      esac
      case "${SUBP%:*}" in
         *.ads | *.adb) ;;
         *) die_usage "--subp: '${SUBP%:*}' is not an Ada source (.ads or .adb)" ;;
      esac
      case "${SUBP##*:}" in
         *[!0-9]*) die_usage "--subp: '${SUBP##*:}' is not a line number" ;;
      esac
      subp_file="$(absolute_file "${SUBP%:*}")"
      [ -n "$subp_file" ] || die_usage "--subp: '${SUBP%:*}' is not a file"
      subp_crate="$(crate_of_path "$subp_file")"
      [ -n "$subp_crate" ] || die_usage "--subp: '$subp_file' is not under libs/<crate>/"
      if [ ${#CRATES[@]} -eq 0 ]; then
         CRATES=("$subp_crate")
      elif [ "${CRATES[0]}" != "$subp_crate" ]; then
         die_usage "--subp: '$subp_file' belongs to crate '$subp_crate', not '${CRATES[0]}'"
      fi
      SUBP="$subp_file:${SUBP##*:}"
      SCOPE=partial
      ;;
   changed)
      BASE="${BASE:-origin/main}"
      git -C "$REPO_ROOT" rev-parse --verify --quiet "$BASE^{commit}" >/dev/null ||
         die_usage "--changed: '$BASE' is not a commit in this repository"
      #  Working tree and index changes against BASE, plus untracked sources,
      #  restricted to the crates this script proves. Deleted files are not
      #  provable and are dropped.
      #
      #  -z keeps git from quoting paths and emits NUL-separated records, so a
      #  file name with a space, a quote or a non-ASCII byte is one record.
      #  The NUL delimiter stays NUL all the way through: a record is read with
      #  `read -d ''`, never with a line reader, and `sort -z` deduplicates the
      #  records without translating them (BSD sort on macOS supports -z).
      #
      #  A path containing a newline cannot survive the rest of this script
      #  (it becomes a line in $UNITS_FILE, the `-u` list), so it is refused
      #  rather than silently split.
      : >"$CHANGED_FILE"
      {
         git -C "$REPO_ROOT" diff -z --name-only --diff-filter=d "$BASE" -- libs
         git -C "$REPO_ROOT" ls-files -z --others --exclude-standard -- libs
      } >"$CHANGED_FILE.raw"
      if [ "$(tr -cd '\n' <"$CHANGED_FILE.raw" | wc -c | tr -d ' ')" -gt 0 ]; then
         die_usage "--changed: a changed path contains a newline, which this script cannot carry"
      fi
      sort -z -u -o "$CHANGED_FILE" "$CHANGED_FILE.raw"
      changed_crates=()
      while IFS= read -r -d '' path; do
         [ -n "$path" ] || continue
         crate="$(crate_of_path "$REPO_ROOT/$path")"
         [ -n "$crate" ] || continue
         case " ${changed_crates[*]-} " in
            *" $crate "*) ;;
            *) changed_crates+=("$crate") ;;
         esac
      done <"$CHANGED_FILE"
      if [ ${#changed_crates[@]} -eq 0 ]; then
         echo "no analysis: no Ada source changed (nothing under libs/<crate>/ differs from $BASE)"
         exit 0
      fi
      if [ ${#CRATES[@]} -eq 0 ]; then
         #  Dependency order, so the crates below reuse fresh results.
         for crate in "${ALL_CRATES[@]}"; do
            case " ${changed_crates[*]} " in *" $crate "*) CRATES+=("$crate") ;; esac
         done
      fi
      SCOPE=partial
      ;;
   full)
      [ ${#CRATES[@]} -eq 0 ] && CRATES=("${ALL_CRATES[@]}")
      ;;
esac

#  Did the caller pin a value itself? Then we must not append ours.
has_arg() {
   local needle="$1" arg
   for arg in ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"}; do
      case "$arg" in
         "$needle" | "$needle"=*) return 0 ;;
         #  gnatprove also takes the level as a suffix: -j0, -j8.
         -j[0-9]*) [ "$needle" = "-j" ] && return 0 ;;
      esac
   done
   return 1
}


#  Absolute paths of the crate's OWN sources: every Ada source of the
#  crate's project whose file lives under libs/<crate>/. Dependencies (and the
#  test/example projects that share the directory tree) are excluded, because
#  `-u` only accepts a unit of the project being proved and gnatprove rejects
#  the rest with "is not a file or compilation unit of any project".
#
#  The primary listing is the project's own (`gprls -U -s`), so it follows
#  Source_Dirs changes instead of assuming `src/`. gprls needs the project's
#  ALI files, which exist only after a build: before the first proof of a
#  fresh checkout the listing is empty, and the `for Source_Dirs` lines of the
#  crate's project files give the directories instead (the same `src` and
#  `../common/src` the project declares, read from the project itself).
crate_sources() {
   local crate="$1" cache="$SOURCES_DIR/$1" dir
   if [ ! -f "$cache" ]; then
      ( cd "$REPO_ROOT/libs/$crate" &&
         alr exec -- gprls -P "$(project_of "$crate")" -U -s 2>/dev/null ) |
         grep "^$REPO_ROOT/libs/$crate/" | sort -u >"$cache.found" || true
         #  gprls -U lists a unit's body and not its spec: add the spec of every
         #  listed body, so that --unit FILE.ads selects the unit as --unit FILE.adb does.
         sed -n 's/\.adb$/.ads/p' "$cache.found" | while IFS= read -r spec; do
            [ -f "$spec" ] && printf '%s\n' "$spec"
         done >>"$cache.found"
         sort -u -o "$cache.found" "$cache.found"
      if [ -s "$cache.found" ]; then
         mv "$cache.found" "$cache"
      else
         rm -f "$cache.found"
         grep -h "for Source_Dirs use (" "$REPO_ROOT/libs/$crate"/*.gpr |
            sed -E 's/.*use \(//; s/\).*//; s/"//g; s/,/ /g' |
            tr ' ' '\n' |
            while IFS= read -r dir; do
               [ -n "$dir" ] || continue
               ( cd "$REPO_ROOT/libs/$crate/$dir" 2>/dev/null && pwd )
            done |
            sort -u |
            while IFS= read -r dir; do
               if [ "$dir" = "$REPO_ROOT/libs/$crate" ] ||
                  [ "${dir#"$REPO_ROOT/libs/$crate"/}" != "$dir" ]; then
                  find "$dir" -maxdepth 1 -type f \( -name '*.ads' -o -name '*.adb' \)
               fi
            done | sort -u >"$cache"
      fi
   fi
   cat "$cache"
}

#  The files the current mode selects in this crate, absolute, one per line:
#  the --unit file, the --subp file, or every changed crate source. Filtered
#  to the crate's own project sources (crate_sources), so a changed file under
#  libs/<crate>/tests/ never reaches gnatprove.
crate_units() {
   local crate="$1" src owned=""
   [ "$MODE" = full ] && return 0
   owned="$(crate_sources "$crate")"
   while IFS= read -r src; do
      [ -n "$src" ] || continue
      case $'\n'"$owned"$'\n' in
         *$'\n'"$src"$'\n'*) printf '%s\n' "$src" ;;
      esac
   done <<EOF
$(case "$MODE" in
     unit) printf '%s\n' "$UNIT" ;;
     subp) printf '%s\n' "${SUBP%:*}" ;;
     changed)
        while IFS= read -r -d '' src; do
           case "$src" in libs/"$crate"/*.ad[bs]) printf '%s\n' "$REPO_ROOT/$src" ;; esac
        done <"$CHANGED_FILE"
        ;;
  esac)
EOF
}

#  Write the `-u` list of one crate into UNITS_FILE: the bare source names of
#  crate_units plus the spec of every body (its contracts are part of the
#  unit), sorted and deduplicated so the argument list is reproducible. The
#  file is left empty when the mode selects nothing the crate owns.
unit_list() {
   local crate="$1" unit
   crate_units "$crate" |
      while IFS= read -r unit; do
         [ -n "$unit" ] || continue
         printf '%s\n' "$(basename "$unit")"
         if [ "${unit##*.}" = "adb" ] && [ -f "${unit%.adb}.ads" ]; then
            printf '%s\n' "$(basename "${unit%.adb}.ads")"
         fi
      done |
      sort -u >"$UNITS_FILE"
}

#  gnatprove switches for one crate, beyond -P and --no-subprojects. One
#  argument per line, so the caller can build an array without word splitting.
#
#  -u and --limit-subp name a source by its BARE file name (the name gnatprove
#  reports), not by path: `-u src/x.ads` fails with "not a file or
#  compilation unit of any project".
#
#  --output=oneline is forced unless the caller sets --output: the baselines
#  are parsed one diagnostic per line (tools/prove_findings.sh), and the
#  default pretty output interleaves source excerpts.
crate_switches() {
   local crate="$1" unit
   if ! has_arg -j; then
      printf '%s\n' "-j${PROOF_JOBS:-0}"
   fi
   if ! has_arg --output; then
      printf '%s\n' "--output=oneline"
   fi

   if [ "$PROOF_CACHE_MODE" != off ] && ! has_arg --memcached-server; then
      if vc="$(vc_dir_of "$crate")"; then
         if mkdir -p "$vc" 2>/dev/null; then
            printf '%s\n' "--memcached-server=file:$vc"
         else
            printf 'prove.sh: cannot create %s; continuing without the VC cache\n' \
               "$vc" >&2
         fi
      fi
   fi
   case "$MODE" in
      unit | changed)
         #  gnatprove takes one -u followed by the bare names of the units to
         #  analyse. No selection means no -u: the whole crate is proved.
         unit_list "$crate"
         if [ -s "$UNITS_FILE" ]; then
            printf '%s\n' "-u"
            while IFS= read -r unit; do
               [ -n "$unit" ] || continue
               printf '%s\n' "$unit"
            done <"$UNITS_FILE"
         fi
         ;;
      subp)
         printf '%s\n' "--limit-subp=$(basename "${SUBP%:*}"):${SUBP##*:}"
         ;;
   esac
}


# ---------------------------------------------------------------------------
#  Self-checks
# ---------------------------------------------------------------------------

#  Verify that a partial-mode gnatprove invocation did what the mode asked for,
#  instead of silently proving the whole crate (a bug here makes every
#  per-unit measurement wrong while everything else still looks healthy):
#    * the command line must carry -u when units were selected;
#    * gnatprove must have produced fresh results for those units only.
#
#  Freshness, not the report: `gnatprove.out` is cumulative — a warm whole-crate
#  run leaves it listing every unit, and a later scoped run only rewrites the
#  sections it re-analysed, so the report still names units this run never
#  touched. The per-unit `<unit>.spark` JSON is rewritten by every analysis of
#  that unit, which makes its mtime the exact "was analysed now" signal.
verify_scope() {
   local crate="$1" marker="$2"
   [ "$SCOPE" = partial ] || return 0
   [ -s "$UNITS_FILE" ] || return 0

   local saw_u=0 arg
   #  `switches` is the caller's array (bash has no array parameters here).
   # shellcheck disable=SC2154
   for arg in ${switches[@]+"${switches[@]}"}; do
      [ "$arg" = "-u" ] && saw_u=1
   done
   if [ "$saw_u" -ne 1 ]; then
      echo "prove.sh: $crate: internal error — the mode selected units but no -u was passed" >&2
      exit 1
   fi

   #  The proof directory of the crate itself, not the sparklib dependency's.
   local dir unit base stale=""
   #  PROOF_DIR was derived and checked (present, report newer than the run
   #  start) by the run loop for every analysed run, whatever the scope.
   dir="$PROOF_DIR"
   [ -n "$dir" ] || { echo "prove.sh: $crate: internal error — no proof directory" >&2; exit 1; }

   #  A selected unit must have been analysed, which gnatprove proves by
   #  writing `<unit>.spark`. That file is also written for a unit whose body
   #  is SPARK_Mode Off (the analysis is empty, the file is not), so its
   #  absence is never legitimate: it means the unit was not analysed at all.
   while IFS= read -r unit; do
      [ -n "$unit" ] || continue
      base="${unit%.ad?}"
      if [ ! -f "$dir/$base.spark" ]; then
         echo "prove.sh: $crate: -u was given $unit but gnatprove left no result" >&2
         echo "  for it ($dir/$base.spark); the analysis did not cover the unit." >&2
         exit 1
      fi
      if [ ! "$dir/$base.spark" -nt "$marker" ]; then
         echo "prove.sh: $crate: $unit was not re-analysed by this run" >&2
         exit 1
      fi
   done <"$UNITS_FILE"
   for unit in "$dir"/*.spark; do
      [ -f "$unit" ] || continue
      [ "$unit" -nt "$marker" ] || continue
      base="$(basename "$unit" .spark)"
      if ! grep -qxE "${base}\.ad[bs]" "$UNITS_FILE"; then
         stale="$stale $base"
      fi
   done
   if [ -n "$stale" ]; then
      echo "prove.sh: $crate: -u did not restrict the analysis; also analysed:$stale" >&2
      echo "  the -u argument list was: $(tr '\n' ' ' <"$UNITS_FILE")" >&2
      exit 1
   fi
}

# ---------------------------------------------------------------------------
#  Dependencies
# ---------------------------------------------------------------------------

#  First-party crates a crate's project imports (`with "aclida_<crate>.gpr"` in
#  its own or its generated config project), as crate names. External projects
#  (anystrings, termicap, ...) are not this script's business: they are read
#  for their contracts and never proved.
crate_deps() {
   {
      grep -ho 'with "aclida_[a-z_]*\.gpr"' \
         "$REPO_ROOT"/libs/"$1"/*.gpr "$REPO_ROOT"/libs/"$1"/config/*.gpr 2>/dev/null
   } |
      sed -E 's/.*with "aclida_(.*)\.gpr"/\1/' |
      while IFS= read -r name; do
         case "$name" in
            common) echo common ;;
            style) echo style ;;
            reflow) echo reflow ;;
            layout) echo layout ;;
            terminal) echo aclida_terminal ;;
            cli) echo cli ;;
            docgen) echo docgen ;;
         esac
      done |
      sort -u
}

#  True when a crate has been analysed: gnatprove writes its units' ALI files
#  into obj/gnatprove/. Those are what a dependent crate's analysis
#  reads; without them gnatprove analyses nothing and reports "no checks
#  generated". The sparklib dependency shares obj/ and is skipped.
crate_proved() {
   local dir
   dir="$(prove_proof_dir "$REPO_ROOT" "$1")" || exit 2
   [ -d "$dir" ] || return 1
   [ -n "$(find "$dir" -name '*.ali' 2>/dev/null | head -1)" ]
}

#  The first-party dependencies of a crate, recursively, in dependency order
#  and each once. Empty when the crate has none.
all_deps() {
   local crate="$1" dep
   for dep in $(crate_deps "$crate"); do
      all_deps "$dep"
      echo "$dep"
   done
}

#  The first-party dependencies of a crate that have not been analysed yet, in
#  dependency order and each once. Empty when the crate can be proved as is.
missing_deps() {
   local crate="$1" seen=" " dep
   for dep in $(all_deps "$crate"); do
      case "$seen" in
         *" $dep "*) continue ;;
      esac
      seen="$seen$dep "
      if ! crate_proved "$dep"; then echo "$dep"; fi
   done
}

# ---------------------------------------------------------------------------
#  Run
# ---------------------------------------------------------------------------

#  GNATprove recurses deeply on large units and needs a large main-thread
#  stack; try to raise the soft limit through the shared helper.  Proof is not
#  fatal without it: warn and continue (the tolerant entry point), unlike the
#  e2e script.
# shellcheck source=tools/stack_limit.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/stack_limit.sh"
aclida_warn_stack

#  Information for a partial selection, never the exit status: are the findings of the crate's
#  selected units the ones tools/proof_baseline/ already records? Compared with the same
#  normalisation as tools/prove_diff.sh (prove_baseline_findings). Args: CRATE LOG TOTAL.
unit_baseline_line() {
   local crate="$1" log="$2" total="$3" baseline new new_count known
   baseline="$REPO_ROOT/tools/proof_baseline/$crate.txt"
   if [ ! -f "$baseline" ]; then
      echo "      no baseline at ${baseline#"$REPO_ROOT"/}: none of the $total finding(s) is known to it"
      return 0
   fi
   prove_findings "$log" "$crate" >"$SCRATCH/unit-findings"
   prove_baseline_findings "$baseline" >"$SCRATCH/unit-baseline"
   #  comm(1) on two sorted multisets: the lines of this selection that the baseline does not
   #  hold, one per occurrence.
   new="$(comm -23 "$SCRATCH/unit-findings" "$SCRATCH/unit-baseline")"
   new_count=0
   if [ -n "$new" ]; then
      new_count="$(printf '%s\n' "$new" | wc -l | tr -d ' ')"
   fi
   known=$((total - new_count))
   if [ "$new_count" -eq 0 ]; then
      echo "      findings = baseline ($known known); run gmake prove-diff for the verdict"
   else
      echo "      NEW findings vs baseline: $new_count ($known known); run gmake prove-diff"
   fi
}

FAILED=()
#  Crates whose run analysed (the only ones "all proved" may name), and crates run at all.
ANALYSED_CRATES=()
RUN_COUNT=0
ANALYSIS_LINES=()
FINDINGS_TOTAL=0
if [ "$PROOF_CACHE_MODE" = refresh ]; then
   refresh_cache
fi
for crate in "${CRATES[@]}"; do
   #  A partial mode proves the selected units of a crate, never the crate:
   #  when the selection holds nothing the crate itself owns (only its tests
   #  changed, say), proving it would analyse everything and hide that.
   if [ "$SCOPE" = partial ] && [ -z "$(crate_units "$crate")" ]; then
      echo "=== $crate"
      #  A changed set may hold only tests: nothing to prove, nothing to fail. An explicit
      #  --unit or --subp naming a file the crate's project does not own is not analysed at
      #  all, and a selection that was not analysed is a failure, never a clean unit.
      if [ "$MODE" != changed ]; then
         echo "FAIL  $crate: the selected file is not a source of the crate's project (not analysed)" >&2
         FAILED+=("$crate")
         continue
      fi
      echo "skip  $crate (no unit selected)"
      continue
   fi

   #  A crate's proof reads its dependencies' gnatprove ALI files: without
   #  them gnatprove analyses nothing and reports the misleading "no checks
   #  generated" (and a zero exit status, so the crate would look green).
   #  Prove the missing first-party dependencies first, in dependency order.
   for dep in $(missing_deps "$crate"); do
      echo "=== $dep (dependency of $crate)"
      started="$(date +%s)"
      config="$REPO_ROOT/libs/$dep/config/$(project_of "$dep" | sed 's/\.gpr$/_config.gpr/')"
      if [ ! -f "$config" ]; then
         ( cd "$REPO_ROOT/libs/$dep" && alr build --stop-after=generation >/dev/null )
      fi
      dep_args=(-j"${PROOF_JOBS:-0}" --output=oneline)
      dep_vc=""
      #  A --memcached-server given by the user (after `--`) is the user's for every run: the
      #  dependency run adds no managed server and no scrub, as the crate run does (crate_switches).
      if [ "$PROOF_CACHE_MODE" != off ] && ! has_arg --memcached-server &&
         dep_vc="$(vc_dir_of "$dep")" &&
         mkdir -p "$dep_vc" 2>/dev/null && vc_guard_enter "$dep" "$dep_vc"; then
         dep_args+=("--memcached-server=file:$dep_vc")
      else
         dep_vc=""
      fi
      #  A dependency run is a full run of the dependency: it publishes its
      #  capture like a direct run, and it removes the previous one first.
      dep_log="$SCRATCH/dep-$dep.log"
      dep_meta="$SCRATCH/dep-$dep.meta"
      dep_start="$SCRATCH/dep-$dep.start"
      printf 'scope=full\nmode=full\nargs=%s\n' "${PROVE_ARGS[*]-}" >"$dep_meta"
      rm -f "$(prove_capture_file "$REPO_ROOT" "$dep")"
      rm -f "$(prove_partial_dir "$REPO_ROOT" "$dep")"/*.txt
      : >"$dep_start"
      ( cd "$REPO_ROOT/libs/$dep" &&
         alr exec -- gnatprove -P "$(project_of "$dep")" --no-subprojects \
            "${dep_args[@]}" ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"} ) \
         >"$dep_log" 2>&1
      status=$?
      if [ -n "$dep_vc" ]; then
         vc_guard_leave "$dep" "$dep_vc"
      fi
      elapsed=$(($(date +%s) - started))
      if [ "$status" -eq 0 ]; then
         echo "ok    $dep (${elapsed}s)"
      else
         #  A dependency that does not pass still produces the ALIs the
         #  dependent crate needs, so the crate is proved anyway; but the red
         #  dependency is a failure of this run (named in FAILED and on stderr),
         #  not a warning. Its own capture is compared by tools/prove_diff.sh
         #  against its own baseline.
         echo "warn  $dep (${elapsed}s) — red, proving $crate anyway"
         FAILED+=("$dep")
         echo "prove.sh: dependency $dep of $crate failed (its proof is red); tools/prove_diff.sh $dep compares it" >&2
      fi
      record_run "$dep" full "$dep_log" "$dep_meta" "$dep_start"
      if [ "$ANALYSED" -eq 1 ]; then
         echo "      capture: ${CAPTURE#"$REPO_ROOT"/}"
      fi
      if ! crate_proved "$dep"; then
         echo "prove.sh: $dep did not produce a proof of its own units;" >&2
         echo "  gnatprove cannot analyse $crate without them." >&2
         exit 1
      fi
   done

   RUN_COUNT=$((RUN_COUNT + 1))
   echo "=== $crate"
   started="$(date +%s)"
   #  Each crate's project imports config/<crate>_config.gpr, which Alire
   #  GENERATES and git ignores: on a fresh checkout gnatprove aborts with
   #  "imported project file ... not found" before analysing anything. Generate
   #  it when missing (what `make generate-config` does; no compilation).
   config="$REPO_ROOT/libs/$crate/config/$(project_of "$crate" | sed 's/\.gpr$/_config.gpr/')"
   if [ ! -f "$config" ]; then
      ( cd "$REPO_ROOT/libs/$crate" && alr build --stop-after=generation >/dev/null )
   fi

   switches=()
   while IFS= read -r arg; do
      [ -n "$arg" ] && switches+=("$arg")
   done <<EOF
$(crate_switches "$crate")
EOF

   #  Remove what this run replaces before it starts, so that a run that
   #  fails leaves no capture for tools/prove_diff.sh to compare: a full run
   #  its last-run.txt and every partial capture, a partial run its own
   #  selection's file. A `-- --clean` run deletes obj/ and exits before
   #  analysing anything: it proves nothing, so it changes no capture.
   if ! has_arg --clean; then
      if [ "$SCOPE" = full ]; then
         rm -f "$(prove_capture_file "$REPO_ROOT" "$crate")"
         rm -f "$(prove_partial_dir "$REPO_ROOT" "$crate")"/*.txt
      else
         rm -f "$(capture_target "$crate" "$SCOPE")"
      fi
   fi

   run_log="$SCRATCH/run.log"
   run_meta="$SCRATCH/run.meta"
   #  Timestamp taken before gnatprove starts: verify_scope uses it to tell
   #  this run's report from a stale one.
   : >"$SCRATCH/run-start"
   {
      printf 'scope=%s\n' "$SCOPE"
      printf 'mode=%s\n' "$MODE"
      printf 'args=%s\n' "${PROVE_ARGS[*]-}"
      crate_units "$crate" | sed 's/^/unit=/'
   } >"$run_meta"
   #  The VC cache of this run, if any: scrubbed before and after gnatprove, under the crate's lock
   #  (vc_guard_enter). A failed pre-scrub drops --memcached-server: this run is uncached.
   vc_arg=""
   for sw in ${switches[@]+"${switches[@]}"}; do
      case "$sw" in
         --memcached-server=file:*) vc_arg="${sw#--memcached-server=file:}" ;;
      esac
   done
   if [ -n "$vc_arg" ] && ! vc_guard_enter "$crate" "$vc_arg"; then
      vc_arg=""
      kept=()
      for sw in ${switches[@]+"${switches[@]}"}; do
         case "$sw" in
            --memcached-server=file:*) ;;
            *) kept+=("$sw") ;;
         esac
      done
      switches=(${kept[@]+"${kept[@]}"})
   fi
   ( cd "$REPO_ROOT/libs/$crate" &&
      alr exec -- gnatprove -P "$(project_of "$crate")" --no-subprojects \
         ${switches[@]+"${switches[@]}"} \
         ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"} ) 2>&1 | tee "$run_log"
   status=${PIPESTATUS[0]}
   if [ -n "$vc_arg" ]; then
      vc_guard_leave "$crate" "$vc_arg"
   fi
   #  "no checks generated" is gnatprove's word for "I analysed nothing": a
   #  clean exit there proves no property, so it is a failure, never a green.
   analysed=0
   if grep -q 'no checks generated' "$run_log" 2>/dev/null; then
      status=1
      echo "prove.sh: $crate: gnatprove analysed no unit (\"no checks generated\")" >&2
      echo "  no body of the crate is in SPARK, or its dependencies carry no" >&2
      echo "  proofs to read. Run \`tools/prove.sh $crate\` again once they do." >&2
   elif grep -q 'Phase 3 of 3' "$run_log" 2>/dev/null; then
      analysed=1
   fi
   #  Checks the proof directory and the -u restriction of a partial run, then
   #  publishes the capture (last-run.txt for a full run, the selection's file
   #  for a partial one) or marks the crate failed. See record_run.
   record_run "$crate" "$SCOPE" "$run_log" "$run_meta" "$SCRATCH/run-start"
   analysed=$ANALYSED
   capture=$CAPTURE
   #  A run that analysed nothing is a failure, unless it is a --clean run of a full
   #  selection: a partial selection must be analysed to pass.
   if [ "$analysed" -eq 0 ] && { ! has_arg --clean || [ "$SCOPE" = partial ]; }; then
      status=1
   fi

   elapsed=$(($(date +%s) - started))
   if [ "$status" -eq 0 ]; then
      echo "ok    $crate (${elapsed}s)"
   else
      echo "FAIL  $crate (${elapsed}s)"
      FAILED+=("$crate")
   fi
   if [ "$analysed" -eq 1 ]; then
      read -r total errors checks <<EOF
$(prove_findings "$run_log" "$crate" | prove_findings_counts)
EOF
      echo "      $total finding(s): $errors error(s), $checks unproved check(s)"
      [ "$capture" != "-" ] && echo "      capture: ${capture#"$REPO_ROOT"/}"
      if [ "$total" -gt 0 ]; then
         FINDINGS_TOTAL=$((FINDINGS_TOTAL + total))
         ANALYSIS_LINES+=("analysis complete: $crate: $errors errors, $checks unproved checks")
         if [ "$SCOPE" = partial ]; then
            unit_baseline_line "$crate" "$run_log" "$total"
         fi
      fi
   fi
   if [ "$analysed" -eq 1 ]; then
      ANALYSED_CRATES+=("$crate")
   fi
done

#  Why nothing was analysed, for the "no analysis" label. A --changed run that ran no crate
#  touches no Ada source of one; otherwise the only way to run and analyse nothing is --clean.
no_analysis_reason() {
   if [ "$MODE" = changed ] && [ "$RUN_COUNT" -eq 0 ]; then
      echo "no Ada source changed"
   elif has_arg --clean; then
      echo "clean only"
   else
      echo "nothing was analysed"
   fi
}

echo "=== summary"
if [ ${#ANALYSIS_LINES[@]} -gt 0 ]; then
   printf '%s\n' "${ANALYSIS_LINES[@]}"
fi
#  "all proved" only for an analysis that ended with no finding at all, and only when a crate
#  was analysed: a run that analysed nothing says so, and claims no proof.
if [ ${#FAILED[@]} -eq 0 ] && [ "$FINDINGS_TOTAL" -eq 0 ]; then
   if [ ${#ANALYSED_CRATES[@]} -gt 0 ]; then
      echo "all proved: ${ANALYSED_CRATES[*]}"
   else
      echo "no analysis: $(no_analysis_reason)"
   fi
fi
if [ ${#FAILED[@]} -gt 0 ]; then
   echo "failed: ${FAILED[*]}"
fi
if [ ${#FAILED[@]} -gt 0 ] || { [ "$SCOPE" = partial ] && [ "$FINDINGS_TOTAL" -gt 0 ]; }; then
   exit 1
fi
exit 0
