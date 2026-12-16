#!/usr/bin/env bash
# test_gate_detach.sh - self-test of tools/gate_detach.py with a fake script (no ssh, no network).
#
# The fake script stands for remote_gate.sh: its last argument picks the behaviour (ok, slow, fail1,
# fail3, hang). Run states go to a temporary ACLIDA_GATE_RUNS. Nothing heavy runs.
#
# Usage: tools/test_gate_detach.sh        (also: gmake test-gate-detach)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
PY=$HERE/gate_detach.py
T=$(mktemp -d "${TMPDIR:-/tmp}/gate-detach-test.XXXXXX")
FAILS=0
CASES=0

export ACLIDA_GATE_RUNS=$T/runs

cleanup() {
   # restore a run directory made read-only by a case, stop the fake scripts still running
   chmod -R u+w "$T" 2>/dev/null || true
   pkill -f "$T" 2>/dev/null || true
   rm -rf "$T"
}
trap cleanup EXIT

check() { # name command...
   local name=$1
   shift
   CASES=$((CASES + 1))
   if "$@"; then
      echo "ok - $name"
   else
      echo "not ok - $name"
      FAILS=$((FAILS + 1))
   fi
}

# The fake remote_gate.sh: the last argument picks what it does.
cat >"$T/fake.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: stands for remote_gate.sh
mode=${*: -1}
case "$mode" in
   ok) printf 'step                     |   RC | duration\nok-step                  |    0 |      1s\n'; exit 0 ;;
   slow) sleep 4
      printf 'step                     |   RC | duration\nslow-step                 |    0 |      4s\n'
      exit 0 ;;
   fail1) echo "no table here"; exit 1 ;;
   fail3) exit 3 ;;
   hang) sleep 60; exit 0 ;;
   *) echo "unknown fixture mode $mode" >&2; exit 9 ;;
esac
EOF

# launch ARGV...: starts a run of the fake script; sets LRC (exit), LOUT (stdout), LERR (stderr file)
launch() {
   set +e
   LOUT=$(python3 "$PY" launch --kind remote --script "$T/fake.sh" --cwd "$T" -- "$@" 2>"$T/launch.err")
   LRC=$?
   set -e
}

# wait_run RUN SECONDS: sets WRC (exit) and WOUT (stdout)
wait_run() {
   set +e
   WOUT=$(python3 "$PY" wait "$1" --seconds "$2" 2>"$T/wait.err")
   WRC=$?
   set -e
}

# ---------------------------------------------------------------------------
# Case 1: launch returns at once while the script sleeps
# ---------------------------------------------------------------------------
START=$SECONDS
launch slow
ELAPSED=$((SECONDS - START))
RUN=${LOUT%%$'\n'*}
RUN_ID=${RUN#state=accepted run=}
check "launch: exit 0" [ "$LRC" -eq 0 ]
check "launch: returns in under 5 s while the script sleeps" [ "$ELAPSED" -lt 5 ]
check "launch: first line is exactly state=accepted run=<32 hex>" \
   grep -Eqx 'state=accepted run=[0-9a-f]{32}' <<<"$RUN"
check "launch: exactly one state line" [ "$(grep -c '^state=' <<<"$LOUT")" -eq 1 ]
check "launch: wait hint names the run" grep -qx "wait: gmake remote-gate-wait RUN=$RUN_ID" <<<"$LOUT"

# ---------------------------------------------------------------------------
# Case 2: a running run, looked at once
# ---------------------------------------------------------------------------
wait_run "$RUN_ID" 0
check "wait 0 on a running run: exit 10" [ "$WRC" -eq 10 ]
check "wait 0 on a running run: state line only" [ "$WOUT" = "state=running run=$RUN_ID" ]

# ---------------------------------------------------------------------------
# Case 3: wait to the end: ok, report replayed; a second wait gives the same output
# ---------------------------------------------------------------------------
wait_run "$RUN_ID" 90
check "wait to the end: exit 0" [ "$WRC" -eq 0 ]
check "wait to the end: last line is state=ok gate_rc=0" \
   [ "$(tail -1 <<<"$WOUT")" = "state=ok run=$RUN_ID gate_rc=0" ]
check "wait to the end: report replayed" grep -q "^slow-step " <<<"$WOUT"
FIRST=$WOUT
wait_run "$RUN_ID" 0
check "terminal replay: exit 0 again" [ "$WRC" -eq 0 ]
check "terminal replay: identical output" [ "$WOUT" = "$FIRST" ]

# ---------------------------------------------------------------------------
# Case 4: concurrent waits on the same run end with the same state
# ---------------------------------------------------------------------------
launch slow
RUN_C=${LOUT%%$'\n'*}
RUN_C=${RUN_C#state=accepted run=}
python3 "$PY" wait "$RUN_C" --seconds 90 >"$T/c1.out" 2>&1 &
P1=$!
python3 "$PY" wait "$RUN_C" --seconds 90 >"$T/c2.out" 2>&1 &
P2=$!
C1RC=0
C2RC=0
wait "$P1" || C1RC=$?
wait "$P2" || C2RC=$?
check "concurrent waits: first exits 0" [ "$C1RC" -eq 0 ]
check "concurrent waits: second exits 0" [ "$C2RC" -eq 0 ]
check "concurrent waits: identical output" cmp -s "$T/c1.out" "$T/c2.out"
check "concurrent waits: final state ok" grep -qx "state=ok run=$RUN_C gate_rc=0" "$T/c1.out"

# ---------------------------------------------------------------------------
# Case 5: script failures: exit 1 and exit 3 are both failed, with gate_rc
# ---------------------------------------------------------------------------
launch fail1
RUN_F=${LOUT%%$'\n'*}
RUN_F=${RUN_F#state=accepted run=}
wait_run "$RUN_F" 90
check "failed exit 1: exit 1" [ "$WRC" -eq 1 ]
check "failed exit 1: state line gate_rc=1" [ "$(tail -1 <<<"$WOUT")" = "state=failed run=$RUN_F gate_rc=1" ]
check "failed exit 1: report replayed" grep -q "^no table here$" <<<"$WOUT"
check "failed exit 1: driver log tail shown" grep -q "script status 1" <<<"$WOUT"

launch fail3
RUN_3=${LOUT%%$'\n'*}
RUN_3=${RUN_3#state=accepted run=}
wait_run "$RUN_3" 90
check "failed exit 3: exit 1" [ "$WRC" -eq 1 ]
check "failed exit 3: state line gate_rc=3" [ "$(tail -1 <<<"$WOUT")" = "state=failed run=$RUN_3 gate_rc=3" ]

# ---------------------------------------------------------------------------
# Case 6: the pilot is SIGKILLed: dead, with the exact resume command (no --resume twice)
# ---------------------------------------------------------------------------
launch --resume hang
RUN_H=${LOUT%%$'\n'*}
RUN_H=${RUN_H#state=accepted run=}
PID=$(cat "$ACLIDA_GATE_RUNS/$RUN_H/pid")
check "dead setup: the pid file names the gate_detach pilot" grep -q gate_detach.py <(ps -o args= -p "$PID")
KIDS=$(pgrep -P "$PID" || true)
kill -9 "$PID"
wait_run "$RUN_H" 5
for kid in $KIDS; do
   pkill -P "$kid" 2>/dev/null || true
   kill "$kid" 2>/dev/null || true
done
check "dead: exit 11" [ "$WRC" -eq 11 ]
check "dead: state line" [ "$(tail -1 <<<"$WOUT")" = "state=dead run=$RUN_H" ]
check "dead: message names the remaining step" \
   grep -qx "dead: pilote terminé sans résultat ; une étape distante peut encore tourner" <<<"$WOUT"
check "dead: exact resume command" \
   grep -qxF "resume: gmake remote-gate DETACH=1 REMOTE_ARGS=\"--resume hang\"" <<<"$WOUT"

# ---------------------------------------------------------------------------
# Case 7: unknown and malformed run ids
# ---------------------------------------------------------------------------
wait_run 00000000000000000000000000000000 0
check "unknown id: exit 12" [ "$WRC" -eq 12 ]
check "unknown id: state line" [ "$WOUT" = "state=unknown run=00000000000000000000000000000000" ]
wait_run ../x 0
check "malformed id: exit 12" [ "$WRC" -eq 12 ]
check "malformed id: state line" [ "$WOUT" = "state=unknown run=../x" ]

# ---------------------------------------------------------------------------
# Case 8: usage errors: exit 2, nothing on stdout
# ---------------------------------------------------------------------------
for seconds in 91 -1 abc; do
   wait_run "$RUN_F" "$seconds"
   check "usage --seconds $seconds: exit 2" [ "$WRC" -eq 2 ]
   check "usage --seconds $seconds: no state line" [ -z "$WOUT" ]
done

# ---------------------------------------------------------------------------
# Case 9: the launch cannot create its state: exit 1 with a message, no state line
# ---------------------------------------------------------------------------
touch "$T/afile"
set +e
LOUT=$(ACLIDA_GATE_RUNS=$T/afile/runs python3 "$PY" launch --kind remote --script "$T/fake.sh" --cwd "$T" -- ok \
   2>"$T/launch.err")
LRC=$?
set -e
check "launch failure: exit 1" [ "$LRC" -eq 1 ]
check "launch failure: message" grep -q "cannot create the run state" "$T/launch.err"
check "launch failure: no state line" [ -z "$LOUT" ]

# ---------------------------------------------------------------------------
# Case 9b: launch arguments are checked before any state is created: exit 2
# ---------------------------------------------------------------------------
set +e
LOUT=$(python3 "$PY" launch --kind remote --script "$T/fake.sh" --cwd "$T" --sha abc -- ok 2>"$T/launch.err")
LRC=$?
set -e
check "launch bad sha: exit 2" [ "$LRC" -eq 2 ]
check "launch bad sha: message" grep -q "must be a full commit id" "$T/launch.err"
set +e
LOUT=$(python3 "$PY" launch --kind remote --script "$T/missing.sh" --cwd "$T" -- ok 2>"$T/launch.err")
LRC=$?
set -e
check "launch missing script: exit 2" [ "$LRC" -eq 2 ]
check "launch missing script: message" grep -q "script not found" "$T/launch.err"

# ---------------------------------------------------------------------------
# Case 10: the pilot cannot write final.rc (run directory read-only): dead, with the error in driver.log
# ---------------------------------------------------------------------------
launch slow
RUN_R=${LOUT%%$'\n'*}
RUN_R=${RUN_R#state=accepted run=}
chmod 0500 "$ACLIDA_GATE_RUNS/$RUN_R"
wait_run "$RUN_R" 30
chmod u+w "$ACLIDA_GATE_RUNS/$RUN_R"
check "unwritable run dir: exit 11 (dead)" [ "$WRC" -eq 11 ]
check "unwritable run dir: the write error is in driver.log" \
   grep -q "Permission denied" "$ACLIDA_GATE_RUNS/$RUN_R/driver.log"

# ---------------------------------------------------------------------------
# Case 11: the make target remote-gate-wait: running is exit 0 (make), a failed run comes through
# make's error exit (the state line is what the caller reads)
# ---------------------------------------------------------------------------
ROOT=$(cd "$HERE/.." && pwd)
launch slow
RUN_W=${LOUT%%$'\n'*}
RUN_W=${RUN_W#state=accepted run=}
set +e
MOUT=$(make -s -C "$ROOT" remote-gate-wait RUN="$RUN_W" WAIT_SECONDS=0 2>&1)
MRC=$?
set -e
check "make wait: a running run is exit 0" [ "$MRC" -eq 0 ]
check "make wait: state line running" grep -qx "state=running run=$RUN_W" <<<"$MOUT"
wait_run "$RUN_W" 90
launch fail3
RUN_W3=${LOUT%%$'\n'*}
RUN_W3=${RUN_W3#state=accepted run=}
set +e
MOUT=$(make -s -C "$ROOT" remote-gate-wait RUN="$RUN_W3" WAIT_SECONDS=90 2>/dev/null)
MRC=$?
set -e
check "make wait: a failed run is not exit 0" [ "$MRC" -ne 0 ]
check "make wait: last line is the failed state" [ "$(tail -1 <<<"$MOUT")" = "state=failed run=$RUN_W3 gate_rc=3" ]
set +e
MOUT=$(make -s -C "$ROOT" remote-gate-wait 2>&1)
MRC=$?
set -e
check "make wait without RUN: exit 2" [ "$MRC" -eq 2 ]
check "make wait without RUN: message" grep -q "set RUN=<id>" <<<"$MOUT"

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "gate-detach self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "gate-detach self-test: all $CASES checks passed"
