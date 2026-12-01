#!/usr/bin/env bash
# prove.sh
# Run GNATprove over the Aclida crates, one crate at a time, on their own
# sources only (KI-039), incrementally.
#
# Each library is proved with --no-subprojects: the units of the crate are
# analysed, its dependencies are read for their contracts but not proved.
# Third-party code in the closure (vss_text through anystrings) is not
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
#                                    path when omitted)
#   tools/prove.sh --subp FILE:LINE [CRATE]
#                                    prove the subprogram declared at FILE:LINE
#   tools/prove.sh --changed [BASE]  prove the units that differ from BASE
#                                    (default origin/main, working tree
#                                    included) and the crates they belong to
#   tools/prove.sh -- ARGS...        pass ARGS to gnatprove (e.g. --mode=check)
#
# Incremental by default. Nothing here passes --clean: the per-crate proof
# directory under obj/ and the VC cache under .proof-cache/ are kept between
# runs, so a re-run with nothing changed replays the previous results. Pass
# `-- --clean` explicitly to reset one crate's obj/ (it exits before
# analysing); the VC cache then still answers for the unchanged units. A
# crate's dependencies keep their own obj trees, so clean ONE crate at a time.
#
# The VC cache is gnatprove's file-backed memcached replacement
# (--memcached-server=file:DIR, gnatprove 15.1 and 16.1.0) rooted OUTSIDE obj/, so it
# survives --clean and can be restored in CI: .proof-cache/<crate>/vc/. Each
# run's raw output is captured next to it (.proof-cache/<crate>/last-run.txt)
# for tools/prove_diff.sh.
#
# GNATprove comes from the crate's Alire environment (`alr exec`). Its report
# per crate is obj/<STRING_TYPE>[/<encoding>]/gnatprove/gnatprove.out (path given
# by the project's Object_Dir).
#
# Results are read ONLY from the directory of the backend (and, for the wide
# backends, the encoding) proven in this run: prove_proof_dir (prove_lib.sh)
# derives it from STRING_TYPE / ANYSTRING_WIDE_ENV_ENCODING, the values the project
# turns into its Object_Dir, and nothing searches obj/. A missing directory, or a
# gnatprove.out not newer than the run start, fails the run (exit 1, message on
# stderr); another backend's tree (obj/wide_wide_string next to a standard run, clean
# or red) is never consulted, so it can produce neither a false red nor a false
# green. The Makefile readers use tools/prove_proof_dir.sh, the same derivation.
#
# Known: libs/cli does not pass yet (SPARK legality errors in several units,
# KI-039); the other crates do.
#
# Environment:
#   PROOF_CACHE_DIR   VC cache and capture root (default .proof-cache at the
#                     repository root; git-ignored). PROOF_CACHE=off disables
#                     the cache.
#   PROOF_JOBS        gnatprove -j level (default 0 = every core). A -j in
#                     `-- ARGS` wins.
#
# Exit codes: 0 every requested crate proved without error; 1 a crate failed;
# 2 invalid invocation.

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
   sed -n '2,66p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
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
#  STRING_TYPE is validated there against the backend names the crates'
#  projects accept, before it becomes part of any path; a bad value exits 2.
prove_backend "${STRING_TYPE:-standard}" >/dev/null

#  Where a crate's VC cache and capture live, under the shared root.
cache_dir_of() {
   prove_cache_dir "$REPO_ROOT" "$1"
}
SCOPE=full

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
         echo "prove.sh: --changed: no crate source differs from $BASE; nothing to prove"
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

   if [ "${PROOF_CACHE:-on}" != "off" ] && ! has_arg --memcached-server; then
      vc="$(cache_dir_of "$crate")/vc"
      if mkdir -p "$vc" 2>/dev/null; then
         printf '%s\n' "--memcached-server=file:$vc"
      else
         printf 'prove.sh: cannot create %s; continuing without the VC cache\n' \
            "$vc" >&2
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
#  into obj/<backend>/gnatprove/. Those are what a dependent crate's analysis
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

#  GNATprove recurses deeply on large units and the vss examples need a large
#  main-thread stack (KI-037); try to raise the soft limit through the shared
#  helper.  Proof is not fatal without it: warn and continue (the tolerant
#  entry point), unlike the e2e / backends scripts.
# shellcheck source=tools/stack_limit.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/stack_limit.sh"
aclida_warn_stack

FAILED=()
PROVED=()
for crate in "${CRATES[@]}"; do
   #  A partial mode proves the selected units of a crate, never the crate:
   #  when the selection holds nothing the crate itself owns (only its tests
   #  changed, say), proving it would analyse everything and hide that.
   if [ "$SCOPE" = partial ] && [ -z "$(crate_units "$crate")" ]; then
      echo "=== $crate"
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
      dep_vc="$(cache_dir_of "$dep")/vc"
      if [ "${PROOF_CACHE:-on}" != "off" ] && mkdir -p "$dep_vc" 2>/dev/null; then
         dep_args+=("--memcached-server=file:$dep_vc")
      fi
      ( cd "$REPO_ROOT/libs/$dep" &&
         alr exec -- gnatprove -P "$(project_of "$dep")" --no-subprojects \
            "${dep_args[@]}" ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"} ) \
         >"$SCRATCH/dep-$dep.log" 2>&1
      status=$?
      elapsed=$(($(date +%s) - started))
      if [ "$status" -eq 0 ]; then
         echo "ok    $dep (${elapsed}s)"
      else
         #  A dependency that does not pass still produces the ALIs the
         #  dependent crate needs (libs/cli, KI-039), so warn and continue;
         #  the crate's own verdict is what this run reports.
         echo "warn  $dep (${elapsed}s) — red, proving $crate anyway"
      fi
      if ! crate_proved "$dep"; then
         echo "prove.sh: $dep did not produce a proof of its own units;" >&2
         echo "  gnatprove cannot analyse $crate without them." >&2
         exit 1
      fi
   done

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

   capture_dir="$(cache_dir_of "$crate")"
   if ! mkdir -p "$capture_dir" 2>/dev/null; then
      capture_dir=""
   fi

   #  A `-- --clean` run deletes obj/ and exits before analysing anything:
   #  it proves nothing, so it must leave the capture the delta comparison
   #  reads exactly as it was. Both files are staged in $SCRATCH and published
   #  together, only for a run that analysed.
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
   ( cd "$REPO_ROOT/libs/$crate" &&
      alr exec -- gnatprove -P "$(project_of "$crate")" --no-subprojects \
         ${switches[@]+"${switches[@]}"} \
         ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"} ) 2>&1 | tee "$run_log"
   status=${PIPESTATUS[0]}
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
   #  Every analysed run, full or partial, must have left a fresh result tree in
   #  the directory of the backend proven (prove_proof_dir); a missing or stale
   #  one is a failure, never a pass, and publishes no capture.
   PROOF_DIR=""
   if [ "$analysed" -eq 1 ]; then
      if ! PROOF_DIR="$(prove_require_proof_dir "$REPO_ROOT" "$crate" "$SCRATCH/run-start")"; then
         status=1
         analysed=0
         PROOF_DIR=""
         echo "prove.sh: $crate: no fresh proof directory of this backend (STRING_TYPE=${STRING_TYPE:-standard})" >&2
      fi
   fi
   #  The -u restriction is the whole point of a partial run: check it before
   #  anything is published, so a broken restriction can never become a
   #  "passing" capture.
   [ "$analysed" -eq 1 ] && verify_scope "$crate" "$SCRATCH/run-start"

   #  Publish the capture in ONE atomic step. The capture file carries its own
   #  metadata as `#key=value` header lines, so the pair (what was run, what it
   #  reported) can never be torn.
   #
   #  The staging file is created INSIDE capture_dir: rename(2) is only atomic
   #  within a filesystem, and $SCRATCH (TMPDIR) is frequently another one
   #  (/tmp on a separate volume, a container mount). Same directory, same
   #  filesystem, guaranteed.
   capture="-"
   if [ "$analysed" -eq 1 ] && [ -n "$capture_dir" ]; then
      staged="$(mktemp "$capture_dir/.last-run.XXXXXX")"
      {
         printf '#prove-capture=1\n'
         sed 's/^/#/' "$run_meta"
         cat "$run_log"
      } >"$staged"
      if mv -f "$staged" "$capture_dir/last-run.txt"; then
         capture="$capture_dir/last-run.txt"
      else
         rm -f "$staged"
      fi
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
   fi
   PROVED+=("$crate")
done

echo "=== summary"
if [ ${#FAILED[@]} -eq 0 ]; then
   echo "all proved: ${PROVED[*]-none}"
   exit 0
fi
echo "failed: ${FAILED[*]}"
exit 1
