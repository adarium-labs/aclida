#!/usr/bin/env bash
# run_prove_flow.sh RAW
#
# The flow analysis gate of libs/cli, as the CI prove-flow job runs it (.github/workflows/ci.yml),
# for the gate step `flow` (tools/gate_steps.txt). It runs `tools/prove.sh cli -- -k --mode=flow`
# with its output in RAW, then decides:
#   - prove.sh exit 0                         green
#   - a line `^prove.sh: dependency ` in RAW  red: a dependency of libs/cli is red (not in the
#                                             cli baseline), the gate fails
#   - any other non-zero exit                 the baseline comparison decides
#                                             (tools/ci/check_prove_flow.sh)
#
# RAW must lie outside the worktree (the gate passes "$REMOTE_GATE_STATE/prove-flow.txt"), so a
# run leaves no file in the checkout.
#
# Usage: tools/ci/run_prove_flow.sh RAW
# Exit codes: the result of the decision above (0 green or within baseline, 1 red, 2 usage).
set -uo pipefail

[ $# -eq 1 ] || { echo "usage: tools/ci/run_prove_flow.sh RAW" >&2; exit 2; }
RAW=$1
case "$RAW" in /*) ;; *) echo "run_prove_flow.sh: RAW must be an absolute path: $RAW" >&2; exit 2 ;; esac

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$REPO_ROOT" || exit 2

rc=0
tools/prove.sh cli -- -k --mode=flow > "$RAW" 2>&1 || rc=$?
if [ "$rc" -eq 0 ]; then
  echo "prove flow: green — libs/cli now passes flow analysis"
  exit 0
fi
if grep -q '^prove.sh: dependency ' "$RAW"; then
  echo "prove flow: FAIL — a dependency of libs/cli is red (see $RAW)" >&2
  exit 1
fi
echo "prove flow: prove.sh exit $rc; comparing the findings with tools/proof_baseline/cli.txt" >&2
exec tools/ci/check_prove_flow.sh "$RAW" tools/proof_baseline/cli.txt cli
