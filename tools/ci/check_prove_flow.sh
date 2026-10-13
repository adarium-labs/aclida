#!/usr/bin/env bash
# check_prove_flow.sh
# Fail when the libs/cli flow-analysis error set grows beyond the committed
# baseline.
#
# `tools/prove.sh cli -- -k --mode=flow` is red by design (KI-039: the crate
# is not SPARK-legal yet, so gnatprove reports the same ~300 flow errors on
# every run). A red job carries no signal unless the *set* is pinned, so this
# gate extracts the unique `(file, message)` pairs of the error diagnostics,
# compares them with tools/ci/prove_flow_baseline.txt, and fails only if a pair
# appears that the baseline does not contain. A regression that removes errors
# passes (and is reported).
#
# Usage:
#   tools/ci/check_prove_flow.sh RAW [BASELINE]
#     RAW       combined output of `tools/prove.sh cli -- -k --mode=flow`
#     BASELINE  default: tools/ci/prove_flow_baseline.txt
#
# Exit codes:
#   0  the current error set is a subset of the baseline
#   1  the set grew (the new pairs are printed), or an input is unusable
#   2  invalid invocation
set -euo pipefail

if [ $# -lt 1 ] || [ $# -gt 2 ]; then
   sed -n '2,23p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
   exit 2
fi

RAW="$1"
BASELINE="${2:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/prove_flow_baseline.txt}"

[ -f "$RAW" ] || { echo "check_prove_flow: raw output '$RAW' not found" >&2; exit 1; }
[ -f "$BASELINE" ] || { echo "check_prove_flow: baseline '$BASELINE' not found" >&2; exit 1; }
[ -s "$BASELINE" ] || { echo "check_prove_flow: baseline '$BASELINE' is empty" >&2; exit 1; }

# Normalise one gnatprove diagnostic to `file: message`. gnatprove prints
# paths as bare source file names for the analysed crate; line/column and the
# `error:` kind are dropped so a moved diagnostic is not a new one.
current="$(mktemp)"
trap 'rm -f "$current"' EXIT

grep -E '^[^:]+\.ad[bs]:[0-9]+:[0-9]+: error: ' "$RAW" \
   | sed -E 's/^([^:]+):[0-9]+:[0-9]+: error: (.*)$/\1: \2/' \
   | sort -u > "$current"

[ -s "$current" ] || {
   echo "check_prove_flow: no error diagnostic parsed from '$RAW' —" >&2
   echo "  the capture failed or the gnatprove report format changed;" >&2
   echo "  refresh the baseline only after checking the raw output by hand." >&2
   exit 1
}

total="$(wc -l < "$current" | tr -d ' ')"
baseline_total="$(wc -l < "$BASELINE" | tr -d ' ')"
new="$(comm -23 "$current" "$BASELINE")"
removed="$(comm -13 "$current" "$BASELINE")"

echo "prove flow: $total unique error(s) now, $baseline_total in the baseline"

if [ -n "$removed" ]; then
   echo "prove flow: $(( $(printf '%s\n' "$removed" | wc -l) )) pair(s) no longer reported:" >&2
   printf '  - %s\n' "$removed" >&2
fi

if [ -n "$new" ]; then
   echo "prove flow: FAIL — $(( $(printf '%s\n' "$new" | wc -l) )) new error pair(s):" >&2
   printf '  + %s\n' "$new" >&2
   exit 1
fi

echo "prove flow: ok — no error pair beyond the baseline"
