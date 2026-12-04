#!/usr/bin/env bash
# prove_diff.sh
# Compare a proof run's findings with the committed baseline and report only
# what changed: NEW findings fail, FIXED findings inform.
#
# "Findings" are the two classes a proof run produces and a human must accept
# or fix: SPARK legality / flow errors (KI-039) and unproved checks. Both are
# normalised to `crate|file|kind|severity|detail` keys with every source
# position erased, so moving code around does not churn the baseline
# (tools/prove_findings.sh holds the normalisation).
#
# Usage:
#   tools/prove_diff.sh [--update-baseline] [CRATE...]
#
#   CRATE...           crates to compare. Default: every crate that has a
#                      capture or a baseline, so a crate with a baseline and
#                      no capture (never proved, or an aborted run that left
#                      none) is a failure, not a silent skip. A crate with
#                      neither is not part of the ratchet and is skipped.
#   --update-baseline  rewrite tools/proof_baseline/<crate>.txt from the
#                      captures (adding crates that have none); exit status
#                      is 1 when any requested crate could not be recorded
#   --help             this text
#
# Input is the capture tools/prove.sh leaves in the cache: for each crate,
# .proof-cache/<prover token>/<crate>/last-run.txt (prove_capture_file in
# prove_lib.sh); the run's metadata is embedded in it as `#key=value` header lines.
# Run prove.sh first.
#
# A partial capture (one produced by --unit, --subp or --changed) only covers
# the units it analysed, so the findings of the units it did not analyse are
# legitimately absent: FIXED findings are reported for a full capture only,
# and NEW findings are always reported.
#
# A capture whose gnatprove invocation differs from the baseline's (a plain
# run versus one with `-- -f --report=all`, say) reports a different finding
# set by construction: NEW findings still fail (a regression under any
# options), but FIXED ones are suppressed and the mismatch is spelled out. The
# baseline records its own invocation in tools/proof_baseline/<crate>.meta.
#
# A capture that analysed nothing ("no checks generated") is an error, never a
# clean comparison: a crate proved without its dependencies' gnatprove ALI
# files gets exactly that output, with a zero exit status. A capture with no
# analysis summary ("Summary logged in" missing: the run died) is an error too.
#
# Before comparison the capture and the baseline are normalised the same way
# (tools/prove_findings.sh, prove_findings_normalise): source positions and the
# prover-status decoration of an unproved check are erased. Two checks that
# differ in file, kind or message stay different; a check reported twice stays
# two findings.
#
# Exit codes:
#   0  no new finding, and every requested crate was compared (or recorded
#      with --update-baseline)
#   1  new findings (printed), or a requested crate has no usable capture, or
#      has no baseline to compare with (--update-baseline: no usable capture)
#   2  invalid invocation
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
BASELINE_DIR="$REPO_ROOT/tools/proof_baseline"
CACHE_ROOT="$(prove_cache_root "$REPO_ROOT")"
#  Dependency order, matching tools/prove.sh (docgen imports aclida_cli.gpr).
ALL_CRATES=("${PROVE_CRATES[@]}")


usage() {
   sed -n '2,/^set -uo pipefail/{/^set -uo pipefail/d;p}' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

die_usage() {
   echo "prove_diff.sh: $*" >&2
   exit 2
}

is_crate() {
   case " ${ALL_CRATES[*]} " in
      *" $1 "*) return 0 ;;
      *) return 1 ;;
   esac
}

UPDATE=0
CRATES=()
while [ $# -gt 0 ]; do
   case "$1" in
      --update-baseline) UPDATE=1 ;;
      -h | --help)
         usage
         exit 0
         ;;
      -*)
         die_usage "unknown option '$1' (see --help)"
         ;;
      *)
         is_crate "$1" || die_usage "unknown crate '$1' (known: ${ALL_CRATES[*]})"
         CRATES+=("$1")
         ;;
   esac
   shift
done

#  The capture of a crate in the CURRENT namespace, or empty. There is no
#  fallback to another namespace: a capture produced by another gnatprove build
#  is a different analysis, and comparing against it would
#  report deltas that mean nothing. prove_lib.sh owns the layout.
capture_of() {
   local file
   file="$(prove_capture_file "$REPO_ROOT" "$1")"
   [ -f "$file" ] && printf '%s\n' "$file"
   return 0
}

#  Default selection: every crate that has a capture or a baseline. A crate
#  with a baseline and no capture is selected, so its missing capture is a
#  failure below and an unproved crate can never pass as "0 NEW". A crate with
#  a capture and no baseline is selected too: that is how a baseline is
#  created with --update-baseline (and a FAIL without it).
if [ ${#CRATES[@]} -eq 0 ]; then
   for crate in "${ALL_CRATES[@]}"; do
      if [ -n "$(capture_of "$crate")" ] || [ -f "$BASELINE_DIR/$crate.txt" ]; then
         CRATES+=("$crate")
      fi
   done
   if [ ${#CRATES[@]} -eq 0 ]; then
      echo "prove_diff.sh: no proof capture under ${CACHE_ROOT#"$REPO_ROOT"/}" >&2
      echo "  run tools/prove.sh first (or set PROOF_CACHE_DIR)" >&2
      exit 1
   fi
fi

#  What a capture's findings depend on besides the sources: the gnatprove
#  switches the run used. A capture from `-- -k --mode=flow` is a subset of a
#  full run by construction, so the two must never be compared as if equal.
prove_signature() {
   sed -n 's/^#\(mode\|args\)=/\1=/p' "$1" 2>/dev/null || true
}

#  One header field of a capture (`#key=value`, written by tools/prove.sh).
prove_field() {
   sed -n "s/^#$2=//p" "$1" 2>/dev/null | head -1
}

STATUS=0
SCRATCH="$(mktemp -d "${TMPDIR:-/tmp}/aclida-prove-diff.XXXXXX")" ||
   die_usage "cannot create a temporary directory"
trap 'rm -rf "$SCRATCH"' EXIT

for crate in "${CRATES[@]}"; do
   capture="$(capture_of "$crate")"
   baseline="$BASELINE_DIR/$crate.txt"

   if [ -z "$capture" ]; then
      echo "prove_diff: $crate: no capture in the current namespace ($(prove_cache_dir "$REPO_ROOT" "$crate"))" >&2
      stale="$(prove_stale_captures "$REPO_ROOT" "$crate")"
      if [ -n "$stale" ]; then
         echo "  captures exist for another prover build; they are not comparable:" >&2
         printf '%s\n' "$stale" | sed "s|^|  |" >&2
      fi
      echo "  run tools/prove.sh $crate" >&2
      STATUS=1
      continue
   fi
   #  An incomplete capture (a partial log, a killed run, a capture written by
   #  another tool) would compare as if it were a whole run: require the
   #  marker gnatprove always logs when it reached the analysis, whatever the
   #  findings are.
   if ! prove_findings_analysed "$capture"; then
      echo "prove_diff: $crate: capture has no analysis report (no \"Summary logged in\") —" >&2
      echo "  the run died before analysing, so its findings mean nothing" >&2
      STATUS=1
      continue
   fi

   #  gnatprove says in as many words when it analysed nothing. A crate that is
   #  genuinely green prints a summary with its check counts instead, so this
   #  test cannot fire on a real improvement, and it applies to a baseline
   #  rewrite as well: an analysis of nothing must not become the baseline.
   if grep -q 'no checks generated' "$capture"; then
      echo "prove_diff: $crate: FAIL — the run analysed nothing (\"no checks generated\")" >&2
      echo "  tools/prove.sh proves a crate's dependencies first; re-run it." >&2
      STATUS=1
      continue
   fi

   current="$SCRATCH/current"
   prove_findings "$capture" "$crate" >"$current"

   if [ "$UPDATE" -eq 1 ]; then
      if ! grep -qE '^[^:]+\.ad[bs]:[0-9]+:[0-9]+: ' "$capture"; then
         #  No diagnostic at all: gnatprove either proved everything or never
         #  reached the analysis. Only the former may reset a baseline.
         if ! grep -q 'Summary logged in' "$capture"; then
            echo "prove_diff: $crate: capture has no analysis summary — refusing to rewrite the baseline" >&2
            STATUS=1
            continue
         fi
      fi
      mkdir -p "$BASELINE_DIR"
      read -r total errors checks <<EOF
$(prove_findings_counts <"$current")
EOF
      #  The invocation that produced the baseline travels with it, in its own
      #  header lines, so the baseline is one self-describing file.
      {
         prove_signature "$capture" | sed 's/^/#/'
         cat "$current"
      } >"$baseline"
      echo "prove_diff: $crate: baseline rewritten — $total finding(s): $errors error(s), $checks unproved check(s)"
      continue
   fi

   if [ ! -f "$baseline" ]; then
      echo "prove_diff: $crate: no baseline at ${baseline#"$REPO_ROOT"/} — create it with --update-baseline" >&2
      STATUS=1
      continue
   fi

   scope="$(prove_field "$capture" scope)"
   #  The invocations must match for FIXED to mean anything: a run with other
   #  switches reports a different finding set by construction.
   signature="$(prove_signature "$capture")"
   baseline_signature="$(prove_signature "$baseline")"
   read -r total errors checks <<EOF
$(prove_findings_counts <"$current")
EOF
   #  A baseline carries its invocation as `#key=value` header lines; they are
   #  not findings and must not enter the difference. Its findings are
   #  normalised exactly as the capture's, and re-sorted: the status erasure
   #  can change the order of the lines the baseline was written in.
   grep -v '^#' "$baseline" | prove_findings_normalise | sort >"$SCRATCH/baseline"
   read -r base_total _ _ <<EOF
$(prove_findings_counts <"$SCRATCH/baseline")
EOF
   new="$(comm -23 "$current" "$SCRATCH/baseline")"
   fixed=""
   if [ "$scope" = "partial" ]; then
      : # a partial run legitimately lacks the findings it did not analyse
   elif [ -n "$baseline_signature" ] && [ "$signature" != "$baseline_signature" ]; then
      echo "prove_diff: $crate: capture invocation differs from the baseline ($(printf '%s' "$signature" | tr '\n' ' ')) vs ($(printf '%s' "$baseline_signature" | tr '\n' ' ')): FIXED not reported"
   else
      fixed="$(comm -13 "$current" "$SCRATCH/baseline")"
   fi

   echo "prove_diff: $crate: $total finding(s) now ($errors error(s), $checks unproved check(s)), $base_total in the baseline"

   if [ -n "$fixed" ]; then
      echo "prove_diff: $crate: FIXED — $(( $(printf '%s\n' "$fixed" | wc -l | tr -d ' ') )) finding(s) no longer reported:" >&2
      printf '%s\n' "$fixed" | sed 's/^/  - /' >&2
      UPDATE_HINT=1
   fi

   if [ -n "$new" ]; then
      echo "prove_diff: $crate: FAIL — $(( $(printf '%s\n' "$new" | wc -l | tr -d ' ') )) NEW finding(s):" >&2
      printf '%s\n' "$new" | sed 's/^/  + /' >&2
      STATUS=1
   fi
done

if [ "$UPDATE" -eq 1 ]; then
   #  A crate that could not be recorded (no usable capture) was reported
   #  above with STATUS=1: the baseline of the others is written, and the run
   #  still fails.
   exit "$STATUS"
fi

if [ "${UPDATE_HINT:-0}" -eq 1 ]; then
   echo "prove_diff: run tools/prove_diff.sh --update-baseline ${CRATES[*]} to record the improvements" >&2
fi

if [ "$STATUS" -eq 0 ]; then
   echo "prove_diff: ok — no new finding in ${CRATES[*]}"
fi
exit "$STATUS"
