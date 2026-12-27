#!/usr/bin/env bash
# check_prove_flow.sh
# Fail when a proof run's findings grow beyond the committed baseline.
#
# `tools/prove.sh cli` is red by design (KI-039: the crate is not SPARK-legal
# yet, so gnatprove reports the same few hundred legality errors on every run;
# it also reports unproved checks in the crates that do pass). A red job
# carries no signal unless the SET of findings is pinned, so this gate
# compares a capture with the baseline of one crate and fails only on a
# finding the baseline does not contain. A regression that removes findings
# passes (and is reported).
#
# This is the CI entry point for the same comparison tools/prove_diff.sh
# makes, kept as a separate command because the prove-flow job feeds it a
# capture from a standalone `tools/prove.sh cli` invocation. The normalisation
# lives in tools/prove_findings.sh, shared by both, so the two can never
# disagree about what a finding is.
#
# Usage:
#   tools/ci/check_prove_flow.sh RAW [BASELINE] [CRATE]
#     RAW       capture of a proof run, e.g. `tools/prove.sh cli > RAW 2>&1`
#     BASELINE  default: tools/proof_baseline/<CRATE>.txt
#     CRATE     crate the capture was produced for (default: cli)
#
# Exit codes:
#   0  the current finding set is a subset of the baseline
#   1  the set grew (the new findings are printed), or an input is unusable
#   2  invalid invocation
set -uo pipefail
#  Byte-wise collation: the baselines are sorted by the script that writes
#  them and read by comm(1) on another machine (macOS vs a C-locale CI runner),
#  so the order must not depend on the locale.
LC_ALL=C
export LC_ALL

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

# shellcheck source=tools/prove_findings.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/prove_findings.sh"

if [ $# -lt 1 ] || [ $# -gt 3 ]; then
   sed -n '2,28p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
   exit 2
fi

RAW="$1"
CRATE="${3:-cli}"
BASELINE="${2:-$REPO_ROOT/tools/proof_baseline/$CRATE.txt}"

[ -f "$RAW" ] || { echo "check_prove_flow: raw output '$RAW' not found" >&2; exit 1; }
#  A crate that proves cleanly has a genuinely empty baseline: that is an
#  answer ("nothing was wrong"), not an unusable input. An empty *capture* is
#  still rejected below.
[ -f "$BASELINE" ] || { echo "check_prove_flow: baseline '$BASELINE' not found" >&2; exit 1; }

current="$(mktemp "${TMPDIR:-/tmp}/aclida-prove-flow.XXXXXX")"
known="$(mktemp "${TMPDIR:-/tmp}/aclida-prove-flow.XXXXXX")"
trap 'rm -f "$current" "$known"' EXIT

prove_findings "$RAW" "$CRATE" >"$current"

#  An incomplete capture is not a passing capture: gnatprove logs
#  "Summary logged in" at the end of every run that reached the analysis, so a
#  log without it died early. One old diagnostic and no marker must fail, not
#  pass as a subset.
if ! prove_findings_analysed "$RAW"; then
   echo "check_prove_flow: '$RAW' has no analysis report (no \"Summary logged in\") —" >&2
   echo "  the run died before analysing; its findings mean nothing." >&2
   exit 1
fi

read -r total errors checks <<EOF
$(prove_findings_counts <"$current")
EOF
#  The baseline is normalised exactly as the capture is (prove_baseline_findings, as
#  tools/prove_diff.sh does): a committed baseline may carry the status decoration of older
#  runs, and a raw comparison turns the same finding into a false NEW.
prove_baseline_findings "$BASELINE" >"$known"
read -r baseline_total _ _ <<EOF
$(prove_findings_counts <"$known")
EOF
new="$(comm -23 "$current" "$known")"
removed="$(comm -13 "$current" "$known")"

echo "prove flow: $total finding(s) now ($errors error(s), $checks unproved check(s)), $baseline_total in the baseline"

#  This gate answers one question: did anything NEW appear? A subset capture
#  (the CI job runs --mode=flow, which never proves) legitimately lacks every
#  check finding of a full baseline, so a full listing of what is missing would
#  bury the signal. Removals are a count, and the full list is one
#  `tools/prove_diff.sh <crate>` away.
if [ -n "$removed" ]; then
   echo "prove flow: $(( $(printf '%s\n' "$removed" | wc -l | tr -d ' ') )) baseline finding(s) not reported by this run"
   echo "  (a --mode=flow run reports no unproved checks; tools/prove_diff.sh lists the difference)"
fi

if [ -n "$new" ]; then
   echo "prove flow: FAIL — $(( $(printf '%s\n' "$new" | wc -l | tr -d ' ') )) new finding(s):" >&2
   printf '%s\n' "$new" | sed 's/^/  + /' >&2
   exit 1
fi

echo "prove flow: ok — no finding beyond the baseline"
