#!/usr/bin/env bash
# Quiet run of one self-test script: its log goes to a temporary file. Success prints the last line
# (the summary); failure prints the whole log and `<script>: FAIL (RC n)`, and the RC is propagated.
# Usage: tools/run_quiet_selftest.sh <script>
set -u
[[ $# -eq 1 ]] || { echo "usage: $0 <script>" >&2; exit 2; }
script="$1"
log="$(mktemp)" || exit 2
trap 'rm -f "$log"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
if bash "$script" >"$log" 2>&1; then rc=0; else rc=$?; fi
if [[ $rc -eq 0 ]]; then
   tail -n 1 "$log"
else
   cat "$log"
   echo "$script: FAIL (RC $rc)"
fi
exit "$rc"
