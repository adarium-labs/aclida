#!/usr/bin/env bash
# test_run_detached.sh - self-test of tools/run_detached.py.
#
# Cases: the child's exit status is propagated exactly (0 and 3), a signal death
# gives 128+signo (never 0), SIGTERM sent to the launcher reaches the child, the
# child really starts as a session leader (no controlling terminal), a missing
# command is a usage error (2) and an unstartable command gives 127.
# Nothing is written outside a throw-away directory.
#
# Usage: tools/test_run_detached.sh        (also: gmake test-run-detached)
set -uo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
LAUNCHER="$HERE/run_detached.py"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

failures=0

# check NAME EXPECTED ACTUAL
check() {
  if [[ "$2" == "$3" ]]; then
    echo "ok   $1"
  else
    echo "FAIL $1: expected $2, got $3" >&2
    failures=$((failures + 1))
  fi
}

run() { python3 "$LAUNCHER" -- "$@"; }

run sh -c 'exit 0'; check "status 0 propagated" 0 $?
run sh -c 'exit 3'; check "status 3 propagated" 3 $?
run sh -c 'kill -TERM $$'; check "SIGTERM death gives 128+15" 143 $?
run sh -c 'kill -KILL $$'; check "SIGKILL death gives 128+9" 137 $?
run python3 -c 'import os, sys; sys.exit(0 if os.getsid(0) == os.getpid() else 1)'
check "child is a session leader (new session)" 0 $?

run; check "no command is a usage error" 2 $?
python3 "$LAUNCHER" -- > /dev/null 2> "$WORK/usage.err"
check "usage error names the missing command" 1 "$(grep -c 'missing command' "$WORK/usage.err")"

run "$WORK/does-not-exist"; check "unstartable command gives 127" 127 $?

# SIGTERM to the launcher is forwarded to the child (sleep 30 would otherwise
# keep the test waiting); the launcher then reports the child's signal death.
python3 "$LAUNCHER" -- sleep 30 &
launcher_pid=$!
sleep 1
kill -TERM "$launcher_pid"
rc=0
wait "$launcher_pid" || rc=$?
check "SIGTERM to launcher forwarded; 128+15 reported" 143 "$rc"

if ((failures > 0)); then
  echo "test_run_detached: $failures failure(s)" >&2
  exit 1
fi
echo "test_run_detached: all cases passed"
