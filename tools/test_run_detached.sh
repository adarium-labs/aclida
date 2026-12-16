#!/usr/bin/env bash
# test_run_detached.sh - self-test of tools/run_detached.py.
#
# Cases: the child's exit status is propagated exactly (0 and 3), a signal death
# gives 128+signo (never 0), SIGTERM sent to the launcher reaches the child, the
# child really starts as a session leader (no controlling terminal), a signal sent to the
# launcher reaches the whole process group (a grandchild ignoring TERM is killed after the
# grace delay, and the launcher returns only after it), a missing command is a usage error (2)
# and an unstartable command gives 127.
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

# A SIGINT ignored by the caller (bash does so for a background job) is not inherited by the command:
# the command gets the default disposition, so 'kill -INT $$' stops it (128+2), it does not print.
inherit_rc=0
(trap '' INT; exec python3 "$LAUNCHER" -- sh -c 'kill -INT $$; echo alive') >"$WORK/inherit.out" 2>&1 \
  || inherit_rc=$?
check "SIGINT ignored by the caller is not inherited: the command stops (128+2)" 130 "$inherit_rc"
check "SIGINT ignored by the caller is not inherited: the command did not print" \
  0 "$(grep -c alive "$WORK/inherit.out" 2>/dev/null || true)"

# The signal reaches the whole process group, and the launcher returns only once the group is empty:
# a grandchild that ignores TERM is killed after the grace delay (1 s here), before the launcher returns.
# shellcheck disable=SC2016 # the single quotes are intended: the inner sh expands its positional parameter
RUN_DETACHED_GRACE_SECONDS=1 python3 "$LAUNCHER" -- sh -c \
  '(trap "" TERM; exec sleep 30) & echo "$!" > "$1"; wait' _ "$WORK/gc.pid" &
group_pid=$!
for _ in $(seq 1 100); do
  [ -s "$WORK/gc.pid" ] && break
  sleep 0.1
done
gc=$(cat "$WORK/gc.pid")
kill -TERM "$group_pid"
rc=0
wait "$group_pid" || rc=$?
check "group: launcher reports the child's death by TERM (128+15)" 143 "$rc"
gone=yes
if kill -0 "$gc" 2>/dev/null && ! grep -q '^State:.*Z' "/proc/$gc/status" 2>/dev/null; then
  gone=no
fi
check "group: grandchild that ignores TERM is gone when the launcher returns" yes "$gone"

if ((failures > 0)); then
  echo "test_run_detached: $failures failure(s)" >&2
  exit 1
fi
echo "test_run_detached: all cases passed"
