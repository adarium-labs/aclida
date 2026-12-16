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
# the fake script appends one line per `hang` launch: a count shows whether a script was launched
export FAKE_LOG=$T/fake-runs.log
: >"$FAKE_LOG"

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
   hang) echo started >>"$FAKE_LOG"; exec sleep 60 ;;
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
   grep -qxF "resume: gmake remote-gate DETACH=1 REMOTE_ARGS='--resume hang'" <<<"$WOUT"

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

# ---------------------------------------------------------------------------
# Case 12: a second pilot finds the run lock held: it launches nothing and writes no result
# ---------------------------------------------------------------------------
FAKE_START=$(wc -l <"$FAKE_LOG")
launch hang
RUN_L=${LOUT%%$'\n'*}
RUN_L=${RUN_L#state=accepted run=}
DIR_L=$ACLIDA_GATE_RUNS/$RUN_L
PID_L=$(cat "$DIR_L/pid")
for _ in $(seq 50); do
   [ "$(wc -l <"$FAKE_LOG")" -gt "$FAKE_START" ] && break
   sleep 0.1
done
FAKE_BEFORE=$(wc -l <"$FAKE_LOG")
set +e
python3 "$PY" pilot "$DIR_L" 2>"$T/second.err"
SRC=$?
set -e
check "lock held: second pilot exit 1" [ "$SRC" -eq 1 ]
check "lock held: message, nothing launched" \
   grep -qx "gate-detach: another pilot holds the run lock; nothing launched" "$T/second.err"
check "lock held: script not launched again" [ "$(wc -l <"$FAKE_LOG")" -eq "$FAKE_BEFORE" ]
check "lock held: pid still the first pilot" [ "$(cat "$DIR_L/pid")" = "$PID_L" ]
check "lock held: no final.rc written by the second pilot" [ ! -e "$DIR_L/final.rc" ]
wait_run "$RUN_L" 0
check "lock held: the first pilot still runs" [ "$WOUT" = "state=running run=$RUN_L" ]
KIDS=$(pgrep -P "$PID_L" || true)
kill -9 "$PID_L"
for kid in $KIDS; do kill "$kid" 2>/dev/null || true; done

# ---------------------------------------------------------------------------
# Case 13: the script has vanished after validation: bash exits 127, the run is failed with gate_rc=127
# ---------------------------------------------------------------------------
RUN_G=$(printf '%032x' 7)
mkdir "$ACLIDA_GATE_RUNS/$RUN_G"
printf '{"kind": "remote", "script": "%s", "cwd": "%s", "argv": ["ok"], "sha": null, "date": "test"}\n' \
   "$T/gone.sh" "$T" >"$ACLIDA_GATE_RUNS/$RUN_G/request.json"
set +e
python3 "$PY" pilot "$ACLIDA_GATE_RUNS/$RUN_G" 2>>"$ACLIDA_GATE_RUNS/$RUN_G/driver.log"
GRC=$?
set -e
check "script gone: the pilot ends normally" [ "$GRC" -eq 0 ]
check "script gone: final.rc is 127" [ "$(cat "$ACLIDA_GATE_RUNS/$RUN_G/final.rc")" = 127 ]
wait_run "$RUN_G" 0
check "script gone: wait exit 1 (failed)" [ "$WRC" -eq 1 ]
check "script gone: state=failed gate_rc=127" [ "$(tail -1 <<<"$WOUT")" = "state=failed run=$RUN_G gate_rc=127" ]
check "script gone: bash reason in the driver tail" grep -q "No such file or directory" <<<"$WOUT"

# ---------------------------------------------------------------------------
# Case 14: the pilot dies before its acknowledgement: the launcher exits 1 with a message, no accepted line
# ---------------------------------------------------------------------------
set +e
LOUT=$(GATE_DETACH_TEST_HOOKS=1 GATE_DETACH_TEST_CRASH_BEFORE_ACK=3 python3 "$PY" launch --kind remote \
   --script "$T/fake.sh" --cwd "$T" -- ok 2>"$T/launch.err")
LRC=$?
set -e
check "pilot dies before ack: launcher exit 1" [ "$LRC" -eq 1 ]
check "pilot dies before ack: message with the pilot code" \
   grep -q "the pilot ended before it was acknowledged (code 3)" "$T/launch.err"
check "pilot dies before ack: no accepted line" [ -z "$LOUT" ]

# ---------------------------------------------------------------------------
# Case 15: the pilot is not acknowledged within the (test) timeout: the launcher exits 1 and the
# stalled pilot launches no script
# ---------------------------------------------------------------------------
FAKE_START=$(wc -l <"$FAKE_LOG")
set +e
LOUT=$(GATE_DETACH_TEST_HOOKS=1 GATE_DETACH_TEST_ACCEPT_TIMEOUT=1 GATE_DETACH_TEST_PILOT_STALL=5 \
   python3 "$PY" launch --kind remote --script "$T/fake.sh" --cwd "$T" -- hang 2>"$T/launch.err")
LRC=$?
set -e
check "not acknowledged in time: launcher exit 1" [ "$LRC" -eq 1 ]
check "not acknowledged in time: message names the timeout" \
   grep -q "the pilot was not acknowledged within 1 s" "$T/launch.err"
check "not acknowledged in time: no accepted line" [ -z "$LOUT" ]
check "not acknowledged in time: no script launched" [ "$(wc -l <"$FAKE_LOG")" -eq "$FAKE_START" ]

# ---------------------------------------------------------------------------
# Case 16: SIGTERM and SIGHUP sent to the pilot are relayed to the script: final.rc 143 / 129, state=failed
# ---------------------------------------------------------------------------
launch hang
RUN_T=${LOUT%%$'\n'*}
RUN_T=${RUN_T#state=accepted run=}
kill -TERM "$(cat "$ACLIDA_GATE_RUNS/$RUN_T/pid")"
wait_run "$RUN_T" 10
check "relay TERM: wait exit 1 (failed)" [ "$WRC" -eq 1 ]
check "relay TERM: state=failed gate_rc=143" [ "$(tail -1 <<<"$WOUT")" = "state=failed run=$RUN_T gate_rc=143" ]
check "relay TERM: relayed to the script" grep -q "relayed signal 15 to the script" <<<"$WOUT"

launch hang
RUN_U=${LOUT%%$'\n'*}
RUN_U=${RUN_U#state=accepted run=}
kill -HUP "$(cat "$ACLIDA_GATE_RUNS/$RUN_U/pid")"
wait_run "$RUN_U" 10
check "relay HUP: wait exit 1 (failed)" [ "$WRC" -eq 1 ]
check "relay HUP: state=failed gate_rc=129" [ "$(tail -1 <<<"$WOUT")" = "state=failed run=$RUN_U gate_rc=129" ]
check "relay HUP: relayed to the script" grep -q "relayed signal 1 to the script" <<<"$WOUT"

# ---------------------------------------------------------------------------
# Case 17: kind local: the wait hint names local-gate-wait; a dead local run gives the local message,
# names its state dir and the relaunch rule (no --resume, no remote wording)
# ---------------------------------------------------------------------------
LSTATE=$T/local-state/feat-x
set +e
LOUT=$(python3 "$PY" launch --kind local --script "$T/fake.sh" --cwd "$T" --state "$LSTATE" -- hang \
   2>"$T/launch.err")
LRC=$?
set -e
RUN_LD=${LOUT%%$'\n'*}
RUN_LD=${RUN_LD#state=accepted run=}
check "local launch: exit 0" [ "$LRC" -eq 0 ]
check "local launch: wait hint names local-gate-wait" grep -qx "wait: gmake local-gate-wait RUN=$RUN_LD" <<<"$LOUT"
PID_LD=$(cat "$ACLIDA_GATE_RUNS/$RUN_LD/pid")
KIDS_LD=$(pgrep -P "$PID_LD" || true)
kill -9 "$PID_LD"
wait_run "$RUN_LD" 5
for kid in $KIDS_LD; do
   pkill -P "$kid" 2>/dev/null || true
   kill "$kid" 2>/dev/null || true
done
check "local dead: exit 11" [ "$WRC" -eq 11 ]
check "local dead: state line" [ "$(tail -1 <<<"$WOUT")" = "state=dead run=$RUN_LD" ]
check "local dead: message" \
   grep -qxF "dead: pilote terminé sans résultat ; une étape locale peut encore tourner" <<<"$WOUT"
check "local dead: names the state dir" grep -qF "lire $LSTATE/<étape>.rc" <<<"$WOUT"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "local dead: relaunch rule, not closing, no --resume" \
   bash -c 'grep -qF "gmake local-gate DETACH=1 LOCAL_ARGS=\"<étapes sans .rc>\"" <<<"$1" \
      && ! grep -q -e remote -e --resume <<<"$1"' _ "$WOUT"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "local launch: --state must be absolute (exit 2, no run)" \
   bash -c 'set +e; python3 "$1" launch --kind local --script "$2" --cwd "$3" --state rel -- ok >/dev/null 2>&1
      [ $? -eq 2 ]' _ "$PY" "$T/fake.sh" "$T"

# ---------------------------------------------------------------------------
# Case 18 (F2): the resume line of a dead run with hostile arguments. Copied into a shell, its value
# runs no substitution (no PWNED file) and gives back exactly the arguments: shlex.split and bash agree
# ---------------------------------------------------------------------------
# shellcheck disable=SC2016 # the single quotes are intended: the argument is the literal text $(touch PWNED)
launch "x y" "a'b" 'c"d' '$(touch PWNED)' hang
RUN_F2=${LOUT%%$'\n'*}
RUN_F2=${RUN_F2#state=accepted run=}
PID_F2=$(cat "$ACLIDA_GATE_RUNS/$RUN_F2/pid")
KIDS_F2=$(pgrep -P "$PID_F2" || true)
kill -9 "$PID_F2"
wait_run "$RUN_F2" 5
for kid in $KIDS_F2; do
   pkill -P "$kid" 2>/dev/null || true
   kill "$kid" 2>/dev/null || true
done
RESUME_F2=$(sed -n 's/^resume: //p' <<<"$WOUT")
check "F2: the dead run prints a resume line" [ -n "$RESUME_F2" ]
check "F2: the value is one single-quoted word after REMOTE_ARGS=" \
   grep -qF "gmake remote-gate DETACH=1 REMOTE_ARGS='" <<<"$RESUME_F2"
VALUE_F2=${RESUME_F2#gmake remote-gate DETACH=1 REMOTE_ARGS=}
# the value, read by bash in the scratch dir of the test: the one layer of quotes is removed, nothing runs
JOINED_F2=$(cd "$T" && bash -c "printf '%s' $VALUE_F2")
check "F2: bash reading the value runs no substitution (no PWNED)" [ ! -e "$T/PWNED" ]
cat >"$T/f2expect.py" <<'EOF'
import shlex
import sys

want = ["--resume", "x y", "a'b", 'c"d', "$(touch PWNED)", "hang"]
sys.exit(0 if shlex.split(sys.argv[1]) == want else 1)
EOF
check "F2: shlex.split of the value gives back exactly the argv" python3 "$T/f2expect.py" "$JOINED_F2"
check "F2: no PWNED file after the check" [ ! -e "$T/PWNED" ]

# ---------------------------------------------------------------------------
# Case 19 (F1): the launcher takes --lock before any run state: a lock held elsewhere is exit 2, and
# no run directory is created; a free lock is taken and the run is accepted (the pilot inherits it)
# ---------------------------------------------------------------------------
wait_file() { # $1: file  (bounded wait, 10 s)
   local _
   for _ in $(seq 1 100); do
      [ -s "$1" ] && return 0
      sleep 0.1
   done
   return 1
}
LK_DIR=$T/lockdir
LK=$LK_DIR/.lock
RUNS_BEFORE=$(find "$ACLIDA_GATE_RUNS" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l)
mkdir -p "$LK_DIR"
(
   exec 81>"$LK"
   flock 81
   echo held >"$T/lk-held"
   sleep 4
) &
LK_HOLDER=$!
check "lock holder acquired it" wait_file "$T/lk-held"
set +e
LOUT=$(python3 "$PY" launch --kind local --script "$T/fake.sh" --cwd "$T" --lock "$LK" -- ok 2>"$T/launch.err")
LRC=$?
set -e
check "lock held: launch exit 2" [ "$LRC" -eq 2 ]
check "lock held: message names the lock" grep -qF "another local-gate run holds $LK" "$T/launch.err"
check "lock held: no state line" [ -z "$LOUT" ]
check "lock held: no run directory created" \
   [ "$(find "$ACLIDA_GATE_RUNS" -mindepth 1 -maxdepth 1 | wc -l)" -eq "$RUNS_BEFORE" ]
wait "$LK_HOLDER"
set +e
LOUT=$(python3 "$PY" launch --kind local --script "$T/fake.sh" --cwd "$T" --lock "$LK" -- ok 2>"$T/launch.err")
LRC=$?
set -e
check "lock free: launch exit 0" [ "$LRC" -eq 0 ]
check "lock free: accepted" grep -Eqx 'state=accepted run=[0-9a-f]{32}' <<<"$LOUT"
RUN_LK=${LOUT%%$'\n'*}
RUN_LK=${RUN_LK#state=accepted run=}
wait_run "$RUN_LK" 90
check "lock free: the run ends ok (the launcher's copy was closed)" \
   [ "$(tail -1 <<<"$WOUT")" = "state=ok run=$RUN_LK gate_rc=0" ]
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "lock --lock is local only: remote kind refused (exit 2)" \
   bash -c 'set +e; python3 "$1" launch --kind remote --script "$2" --cwd "$3" --lock "$4" -- ok >/dev/null 2>&1
      [ $? -eq 2 ]' _ "$PY" "$T/fake.sh" "$T" "$LK"

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "gate-detach self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "gate-detach self-test: all $CASES checks passed"
