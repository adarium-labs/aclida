#!/usr/bin/env bash
# check_spark_mode_ratchet.sh
#
# Ratchet on the unit-level SPARK_Mode of the Ada sources under libs/*/src (KI-052): the set of files
# whose unit states no SPARK_Mode may only shrink. The check reads git blobs only, never the working
# tree: the sources are read at REV, the listed files are also read at BASE for the reintroduction rule.
# The reader is tools/spark_mode.awk, shared with tools/pre_review.sh.
#
# The list is tools/spark_mode_baseline.txt, read as the git blob of the scanned revision (REV, HEAD by
# default), like the sources: a modified but uncommitted list has no effect on the verdict. A list absent
# or unreadable at REV is a repository error (exit 2). One repository-relative path per line, sorted
# (LC_ALL=C), unique. Blank lines and lines starting with '#' are ignored. Any other form is a FAIL.
#
# Output: one line per file, then a summary:
#   SPARK-MODE <VERDICT> <path>: <detail>
#   SPARK-MODE summary: N omissions, M listed, K FIXED, F failing: PASS|FAIL
# Verdicts that FAIL:
#   NEW            a unit without SPARK_Mode that is not in the list;
#   UNDET          a unit whose mode the reader does not determine (on REV, or on BASE for a listed unit);
#   READ           a blob that cannot be read;
#   REINTRODUCED   a listed unit without SPARK_Mode on REV that states one on BASE;
#   ADDED          a listed unit that does not exist on BASE (the list was extended);
#   BASELINE       a list line that is not a libs/*/src Ada path, is not sorted, or is a duplicate.
# Verdicts that pass:
#   LISTED         a listed unit still without SPARK_Mode;
#   FIXED          a listed path that now states a mode, or that no longer exists on REV.
# A unit that states SPARK_Mode off counts as stating its mode (explicit).
#
# Usage: tools/check_spark_mode_ratchet.sh [--base <ref>] [--rev <ref>]   (defaults: main, HEAD)
# Exit:  0 when no verdict FAILs; 1 when one does; 2 on a usage or repository error (for example a list
#        that cannot be read at REV, or a source tree that cannot be listed).

set -euo pipefail
export LC_ALL=C

usage() { echo "usage: tools/check_spark_mode_ratchet.sh [--base <ref>] [--rev <ref>]" >&2; }

die() {
   echo "check_spark_mode_ratchet: $*" >&2
   exit 2
}

BASE="main"
REV="HEAD"
while (( $# > 0 )); do
   case "$1" in
      --base)
         if [[ $# -lt 2 || -z "$2" ]]; then die "--base needs a ref (gmake check-spark-mode BASE=<ref>)"; fi
         BASE="$2"
         shift 2
         ;;
      --rev)
         if [[ $# -lt 2 || -z "$2" ]]; then die "--rev needs a ref"; fi
         REV="$2"
         shift 2
         ;;
      -h|--help) usage; exit 0 ;;
      *) echo "check_spark_mode_ratchet: unknown argument '$1'" >&2; usage; exit 2 ;;
   esac
done

git rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository"
REV_SHA="$(git rev-parse --verify --quiet "$REV^{commit}")" || die "'$REV' is not a commit"
BASE_SHA="$(git rev-parse --verify --quiet "$BASE^{commit}")" || die "'$BASE' is not a commit"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AWK_FILE="$SCRIPT_DIR/spark_mode.awk"
[[ -r "$AWK_FILE" ]] || die "cannot read $AWK_FILE"
LIST_PATH="tools/spark_mode_baseline.txt"
SRC_RE='^libs/[^/]+/src/([^/]+/)*[^/]+\.ad[sb]$'

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# list_sources <sha>: the Ada sources under libs/*/src at a commit, one path per line, in git order.
# A quoted path (git's C-style quoting) is refused rather than dropped.
list_sources() {
   local sha="$1" p
   git ls-tree -r --name-only "$sha" -- libs > "$WORK/tree" || die "cannot list libs/ at $sha"
   while IFS= read -r p; do
      case "$p" in
         '"'*) die "quoted path under libs/ at $sha: $p" ;;
      esac
      if [[ "$p" =~ $SRC_RE ]]; then
         printf '%s\n' "$p"
      fi
   done < "$WORK/tree"
}

# classify <sha> <path>: sets CLS (omission|explicit|undet|read) and DETAIL from the blob at that commit.
classify() {
   local sha="$1" path="$2" blob="$WORK/blob" fields status kind line why
   CLS=""
   DETAIL=""
   if ! git cat-file blob "$sha:$path" > "$blob" 2>/dev/null; then
      CLS="read"
      DETAIL="cannot read the blob at $sha"
      return 0
   fi
   if (( $(LC_ALL=C tr -cd '\000' < "$blob" | wc -c) > 0 )); then
      CLS="undet"
      DETAIL="binary file"
      return 0
   fi
   if ! fields="$(awk -f "$AWK_FILE" "$blob")"; then
      CLS="undet"
      DETAIL="reader failed"
      return 0
   fi
   IFS=$'\t' read -r status kind line why <<<"$fields" || true
   case "$status" in
      EXPLICIT)
         CLS="explicit"
         DETAIL="SPARK_Mode $why ($kind, line $line)"
         ;;
      MISSING)
         CLS="omission"
         DETAIL="$kind, line $line, no SPARK_Mode at unit level"
         ;;
      UNDET)
         CLS="undet"
         DETAIL="line $line: $why"
         ;;
      *)
         CLS="undet"
         DETAIL="reader gave no answer"
         ;;
   esac
}

N_OMISSIONS=0
N_LISTED=0
N_FIXED=0
N_FAILING=0

# emit <VERDICT> <path> <detail>: one output line; the FAIL verdicts count.
emit() {
   printf 'SPARK-MODE %s %s: %s\n' "$1" "$2" "$3"
   case "$1" in
      NEW|UNDET|READ|REINTRODUCED|ADDED|BASELINE) N_FAILING=$((N_FAILING + 1)) ;;
      FIXED) N_FIXED=$((N_FIXED + 1)) ;;
   esac
}

list_sources "$REV_SHA" > "$WORK/src-rev"
list_sources "$BASE_SHA" > "$WORK/src-base"
# The list is read from the blob at REV (decision O-TG-1), never from the working tree. A missing or
# unreadable list is a repository error: the check never passes without it.
git cat-file blob "$REV_SHA:$LIST_PATH" > "$WORK/list" 2>/dev/null || die "cannot read $LIST_PATH at $REV"

# The list: valid entries, in order. A bad line is a BASELINE FAIL and is not an entry.
declare -A LISTED=()
ENTRIES=()
prev=""
line_no=0
while IFS= read -r entry || [[ -n "$entry" ]]; do
   line_no=$((line_no + 1))
   if [[ -z "$entry" || "$entry" == \#* ]]; then
      continue
   fi
   if [[ ! "$entry" =~ $SRC_RE ]]; then
      emit BASELINE "$LIST_PATH:$line_no" "not a libs/*/src Ada path: $entry"
      continue
   fi
   if [[ -n "$prev" && ! "$entry" > "$prev" ]]; then
      if [[ "$entry" == "$prev" ]]; then
         emit BASELINE "$LIST_PATH:$line_no" "duplicate entry: $entry"
      else
         emit BASELINE "$LIST_PATH:$line_no" "not sorted (after $prev): $entry"
      fi
      continue
   fi
   prev="$entry"
   LISTED["$entry"]=1
   ENTRIES+=("$entry")
done < "$WORK/list"
N_LISTED=${#ENTRIES[@]}

# Presence on BASE (for the reintroduction and list-extension rules).
declare -A BASE_PRESENT=()
while IFS= read -r p; do
   BASE_PRESENT["$p"]=1
done < "$WORK/src-base"

# The state of every source on REV.
declare -A REV_PRESENT=()
declare -A REV_CLS=()
declare -A REV_DETAIL=()
while IFS= read -r p; do
   REV_PRESENT["$p"]=1
   classify "$REV_SHA" "$p"
   REV_CLS["$p"]="$CLS"
   REV_DETAIL["$p"]="$DETAIL"
done < "$WORK/src-rev"

# Every source on REV: an unlisted unit without a mode is NEW; an undetermined or unreadable unit is
# UNDET or READ whether it is listed or not. A listed omission is judged with the list below.
while IFS= read -r p; do
   case "${REV_CLS[$p]}" in
      explicit) ;;
      omission)
         N_OMISSIONS=$((N_OMISSIONS + 1))
         if [[ -z "${LISTED[$p]:-}" ]]; then
            emit NEW "$p" "${REV_DETAIL[$p]}; not in $LIST_PATH"
         fi
         ;;
      undet|read)
         emit "$(tr 'a-z' 'A-Z' <<<"${REV_CLS[$p]}")" "$p" "${REV_DETAIL[$p]}"
         ;;
   esac
done < "$WORK/src-rev"

# Every listed path that is an omission on REV (the others are FIXED or reported above).
for entry in "${ENTRIES[@]}"; do
   if [[ -z "${REV_PRESENT[$entry]:-}" ]]; then
      emit FIXED "$entry" "no longer in $REV"
      continue
   fi
   case "${REV_CLS[$entry]}" in
      explicit)
         emit FIXED "$entry" "now states ${REV_DETAIL[$entry]}"
         ;;
      omission)
         if [[ -z "${BASE_PRESENT[$entry]:-}" ]]; then
            emit ADDED "$entry" "listed, but absent on $BASE"
            continue
         fi
         classify "$BASE_SHA" "$entry"
         case "$CLS" in
            explicit) emit REINTRODUCED "$entry" "no SPARK_Mode on $REV but $DETAIL on $BASE" ;;
            omission) emit LISTED "$entry" "${REV_DETAIL[$entry]}" ;;
            *) emit "$(tr 'a-z' 'A-Z' <<<"$CLS")" "$entry" "on $BASE: $DETAIL" ;;
         esac
         ;;
      undet|read) ;;  # already reported above
   esac
done

if (( N_FAILING > 0 )); then
   RESULT="FAIL"
else
   RESULT="PASS"
fi
printf 'SPARK-MODE summary: %d omissions, %d listed, %d FIXED, %d failing: %s\n' \
   "$N_OMISSIONS" "$N_LISTED" "$N_FIXED" "$N_FAILING" "$RESULT"
if (( N_FAILING > 0 )); then
   exit 1
fi
exit 0
