#!/usr/bin/env bash
# test_local_gate.sh - self-test of tools/local_gate.sh on a throw-away git repository.
#
# The steps come from a test-only step table (REMOTE_GATE_STEP_TABLE) in a fixture checkout;
# nothing heavy runs, nothing touches the network or a host. The real table is checked with
# --dry-run only.
#
# Usage: tools/test_local_gate.sh        (also: gmake test-local-gate)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT=$HERE/local_gate.sh
T=$(mktemp -d "${TMPDIR:-/tmp}/local-gate-test.XXXXXX")
cleanup() { rm -rf "$T"; }
trap cleanup EXIT

DEV=$T/dev
STATE_BASE=$T/state
STATE=$STATE_BASE/feat-local
FAILS=0
CASES=0

export LOCAL_GATE_STATE=$STATE_BASE
export REMOTE_GATE_HEAVY_LOCK=$T/heavy.lock
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export GIT_CONFIG_NOSYSTEM=1
# A terminal colour hint the steps must not see: the driver removes it.
export COLORFGBG='15;0'
# Test hooks are honoured only with their opt-in (this self-test is the one place that sets them)
export LOCAL_GATE_TEST_HOOKS=1
export RUN_DETACHED_TEST_HOOKS=1
# Grace delay of run_detached.py before a descendant that ignores the signal is killed (test only)
export RUN_DETACHED_GRACE_SECONDS=3
# Run state of the detached runs (--detach): a private directory, so "no run state" is checkable
export ACLIDA_GATE_RUNS=$T/runs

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

# gate [args...]: run the driver in $DEV; sets RC, OUT (stdout), ERR (stderr)
gate() {
   set +e
   OUT=$(cd "$DEV" && bash "$SCRIPT" "$@" 2>"$T/err")
   RC=$?
   set -e
}

has_row() { # step rc sha12: a table row of a local run
   grep -Eq "^$1 +\| +$2 \| +[0-9]+s \| local +\| $3\$" <<<"$OUT"
}

# ---------------------------------------------------------------------------
# Fixture: a checkout on branch feat/local, and a test-only step table
# ---------------------------------------------------------------------------
git init -q -b main "$DEV"
echo base >"$DEV/README"
mkdir -p "$DEV/.serena"
echo "project: base" >"$DEV/.serena/project.yml"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "chore: fixture main"
git -C "$DEV" checkout -q -b feat/local
echo a >"$DEV/a.txt"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "feat: a"
SHA=$(git -C "$DEV" rev-parse HEAD)
SHA12=${SHA:0:12}

cat >"$T/steps.table" <<'EOF'
# test-only table
ok-step|no||true
bad-step|no||exit 3
heavy-step|yes||printf 'heavy\n' > "$REMOTE_GATE_STATE/heavy-ran.txt"
session-step|no||python3 -c 'import os, sys; open(sys.argv[1], "w").write(str(os.getsid(0)))' "$REMOTE_GATE_STATE/sid.txt"
pre-review|yes|BASE|echo pre-review-stub
count-step|no||echo x >> "$REMOTE_GATE_STATE/count.txt"; sleep 2
preset pair ok-step env-step
EOF
# Environment of a step: envstep writes COLORFGBG, stdin, the state dir and the slug (REMOTE_GATE_SLUG)
cat >"$T/envstep.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: the environment a step gets
echo "${COLORFGBG-unset}|$(tty -s && echo tty || echo notty)|$REMOTE_GATE_STATE|${REMOTE_GATE_SLUG-}" \
   >"$REMOTE_GATE_STATE/env.txt"
EOF
# Request arguments: argstep echoes what it received (the caller's environment and its arguments);
# long-step records its pid and sleeps (interrupt and SIGKILL cases); dirty-probe never runs in a refusal
cat >"$T/argstep.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: echo the environment and the request arguments (after the 'stub' placeholder)
shift
echo "env=${PRE_REVIEW_ALLOW-unset} args=$*" | tee -a "$REMOTE_GATE_STATE/argruns.txt"
EOF
cat >"$T/long-step.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: a long step; its pid is kept so that a test can stop it
echo "$$" >"$REMOTE_GATE_STATE/long.pid"
echo started >>"$REMOTE_GATE_STATE/long-started.txt"
exec sleep 30
EOF
# heavy-tree: a heavy step with two descendants. One ignores TERM, INT and HUP (only SIGKILL after the
# grace delay ends it); the other, a plain sleep started by python3 (default dispositions), must be
# ended by the relayed signal at once. The heavy lock must stay held until the first one is gone.
cat >"$T/heavy-tree.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: a heavy step with a descendant that ignores the signals and a plain one
(trap '' TERM INT HUP; exec sleep 60) &
echo "$!" >"$REMOTE_GATE_STATE/tree.pid"
python3 -c 'import subprocess; print(subprocess.Popen(["sleep", "60"]).pid)' >"$REMOTE_GATE_STATE/plain.pid"
echo started >"$REMOTE_GATE_STATE/tree-started.txt"
wait
EOF
cat >>"$T/steps.table" <<EOF
env-step|no||bash $T/envstep.sh
argstep|no|BASE,PRE_REVIEW_ALLOW|bash $T/argstep.sh stub
long-step|no||bash $T/long-step.sh
heavy-tree|yes||bash $T/heavy-tree.sh
dirty-probe|no||true
EOF
export REMOTE_GATE_STEP_TABLE=$T/steps.table

# ---------------------------------------------------------------------------
# Usage and dry run: no step runs, no state written
# ---------------------------------------------------------------------------
gate --help
check "help: exit 0" [ "$RC" -eq 0 ]
check "help: lists the steps" grep -q "^  ok-step " <<<"$OUT"
check "help: lists the preset" grep -q "^  pair  ok-step env-step" <<<"$OUT"

gate --dry-run ok-step
check "dry run: exit 0" [ "$RC" -eq 0 ]
check "dry run: plan printed" grep -q "DRY RUN (no step runs)" <<<"$OUT"
check "dry run: no state dir created" [ ! -e "$STATE_BASE" ]

gate nope
check "unknown step: exit 2" [ "$RC" -eq 2 ]
check "unknown step: message" grep -q "unknown step 'nope'" "$T/err"

gate pair ok-step
check "preset with another step: exit 2" [ "$RC" -eq 2 ]
check "preset with another step: message" grep -q "is a preset: give it alone" "$T/err"

gate pre-review:BASE=a';rm'
check "invalid argument value: exit 2" [ "$RC" -eq 2 ]

gate ok-step:BASE=main
check "argument on a step without one: exit 2" [ "$RC" -eq 2 ]

gate
check "no step: exit 2" [ "$RC" -eq 2 ]

# ---------------------------------------------------------------------------
# A run: RC propagation, one row per step, failing step does not stop the next one
# ---------------------------------------------------------------------------
gate ok-step bad-step env-step heavy-step
check "run: exit 1 when a step fails" [ "$RC" -eq 1 ]
check "run: ok-step row RC 0 at the tested HEAD" has_row ok-step 0 "$SHA12"
check "run: bad-step row RC 3" has_row bad-step 3 "$SHA12"
check "run: env-step row runs after the failure, RC 0" has_row env-step 0 "$SHA12"
check "run: heavy-step row RC 0" has_row heavy-step 0 "$SHA12"
check "run: summary on stderr" grep -q "local-gate: 1 of 4 step(s) failed" "$T/err"
check "run: .rc written per step (ok-step)" [ "$(cat "$STATE/ok-step.rc")" = 0 ]
check "run: .rc written per step (bad-step)" [ "$(cat "$STATE/bad-step.rc")" = 3 ]
check "run: .meta records the tested head" grep -qx "head=$SHA" "$STATE/bad-step.meta"
check "run: .log written per step" grep -q "== bad-step at $SHA" "$STATE/bad-step.log"
check "run: env-step saw COLORFGBG unset" grep -q "^unset|" "$STATE/env.txt"
check "run: env-step stdin is not a terminal" grep -q "|notty|" "$STATE/env.txt"
check "run: env-step has the state dir" grep -qF "|$STATE" "$STATE/env.txt"
check "run: env-step has the slug of the state dir (REMOTE_GATE_SLUG)" \
   grep -qF "|$STATE|$(basename "$STATE")" "$STATE/env.txt"
check "run: heavy step ran" [ -f "$STATE/heavy-ran.txt" ]
check "run: heavy step took the heavy lock file" [ -f "$REMOTE_GATE_HEAVY_LOCK" ]
check "run: the checkout is untouched (no file from a step)" \
   [ -z "$(git -C "$DEV" status --porcelain)" ]

# A second run of the same steps replaces the results (no stale .rc of an earlier run)
gate ok-step bad-step
check "rerun: bad-step rc replaced" [ "$(cat "$STATE/bad-step.rc")" = 3 ]

# Each step starts in a new POSIX session (tools/run_detached.py, start_new_session): the step's
# session id is not the session of this test, and the driver names the launcher, not setsid(1)
gate session-step
check "session: step exit 0" [ "$RC" -eq 0 ]
check "session: step runs in a new session (not the test's)" \
   [ "$(cat "$STATE/sid.txt")" != "$(python3 -c 'import os; print(os.getsid(0))')" ]
# shellcheck disable=SC2016 # the single quotes are intended: the text searched is the driver's source
check "session: driver starts steps through run_detached.py" \
   grep -qF 'run_detached.py" -- bash "$runner"' "$SCRIPT"
check "session: no setsid(1) call left in the driver" \
   [ "$(grep -cE 'setsid -w|command -v setsid' "$SCRIPT")" -eq 0 ]

# No flock (macOS without util-linux): light steps run, a heavy step is refused before any step
NOFLOCK_BIN=$T/noflock-bin
mkdir -p "$NOFLOCK_BIN"
for tool in bash git sed tr date mkdir cat rm mv printf python3 grep sort dirname; do
   ln -s "$(command -v "$tool")" "$NOFLOCK_BIN/$tool"
done
# Its own state base: a refused heavy step must leave no .rc, and the main state keeps the results
# of the runs above (a removed .rc there would read as a lost step, which is tested on its own)
NF_BASE=$T/noflock-state
set +e
OUT=$(cd "$DEV" && LOCAL_GATE_STATE=$NF_BASE PATH="$NOFLOCK_BIN" bash "$SCRIPT" ok-step 2>"$T/err")
RC=$?
set -e
check "no flock, light step: exit 0" [ "$RC" -eq 0 ]
set +e
OUT=$(cd "$DEV" && LOCAL_GATE_STATE=$NF_BASE PATH="$NOFLOCK_BIN" bash "$SCRIPT" heavy-step 2>"$T/err")
RC=$?
set -e
check "no flock, heavy step: exit 2" [ "$RC" -eq 2 ]
check "no flock, heavy step: names the missing tool" grep -q "local-gate: flock not found" "$T/err"
check "no flock, heavy step: not run (no .rc)" [ ! -e "$NF_BASE/feat-local/heavy-step.rc" ]
check "no flock, heavy step: main state untouched" [ "$(cat "$STATE/heavy-step.rc")" = 0 ]

# ---------------------------------------------------------------------------
# Preset and argument
# ---------------------------------------------------------------------------
gate pair
check "preset alone: exit 0" [ "$RC" -eq 0 ]
check "preset alone: ok-step row" has_row ok-step 0 "$SHA12"
check "preset alone: env-step row" has_row env-step 0 "$SHA12"
check "preset alone: summary on stdout" grep -q "local-gate: all 2 step(s) passed" <<<"$OUT"

gate pre-review:BASE=main
check "pre-review:BASE=main: exit 0" [ "$RC" -eq 0 ]
check "pre-review:BASE=main: argument in the command" \
   grep -q "pre-review-stub BASE=main" "$STATE/pre-review.log"

# ---------------------------------------------------------------------------
# Dirty checkout: refused before any step; an untracked file does not refuse
# ---------------------------------------------------------------------------
echo change >>"$DEV/README"
gate ok-step
check "dirty tracked file: exit 2" [ "$RC" -eq 2 ]
check "dirty tracked file: message" grep -q "uncommitted tracked changes" "$T/err"
gate --dry-run ok-step
check "dirty tracked file: dry run still prints the plan" [ "$RC" -eq 0 ]
git -C "$DEV" checkout -q -- README

echo untracked >"$DEV/untracked.txt"
gate ok-step
check "untracked file does not refuse: exit 0" [ "$RC" -eq 0 ]
rm -f "$DEV/untracked.txt"

# ---------------------------------------------------------------------------
# The real table, shared with the remote gate: the closing line in dry run
# ---------------------------------------------------------------------------
CLOSING_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run closing)
ORDER=$(sed -n 's/^  \([a-z0-9-]*\) *heavy=.*/\1/p' <<<"$CLOSING_PLAN" | tr '\n' ' ')
check "closing (real table) expands in order" \
   [ "$ORDER" = "build-dev build-style-dev build-style-release build-release build-all-crates test-cli test check-client probe-help-surface probe-framework-only probe-execution-context e2e prove prove-diff-common prove-diff-style prove-diff-reflow prove-diff-layout prove-diff-aclida-terminal prove-diff-cli prove-diff-docgen flow coverage reqs pot dco pre-review " ]
check "closing (real table) pre-review gets BASE=main" \
   grep -Eq 'pre-review +heavy=yes gmake pre-review BASE=main$' <<<"$CLOSING_PLAN"
FAST_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run fast)
FAST_ORDER=$(sed -n 's/^  \([a-z0-9-]*\) *heavy=.*/\1/p' <<<"$FAST_PLAN" | tr '\n' ' ')
check "fast (real table) expands to ci-local-fast then coverage" \
   [ "$FAST_ORDER" = "ci-local-fast coverage " ]
REAL_HELP=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --help 2>&1)
check "help (real table): lists the fast preset" \
   grep -q "^  fast  ci-local-fast coverage" <<<"$REAL_HELP"
check "help (real table): lists the test step" \
   grep -Eq "^  test +heavy=yes gmake test$" <<<"$REAL_HELP"
check "help (real table): lists a probe step, heavy" \
   grep -Eq "^  probe-execution-context +heavy=yes" <<<"$REAL_HELP"
check "closing (real table) probe row runs its CI script, heavy" \
   grep -Eq 'probe-framework-only +heavy=yes libs/cli/tests/scripts/check_framework_only.sh$' <<<"$CLOSING_PLAN"
check "driver and remote gate read the same table" \
   bash -c "grep -q gate_steps.txt '$SCRIPT' && grep -q gate_steps.txt '$HERE/remote_gate.sh'"

# ---------------------------------------------------------------------------
# Waiver argument (PRE_REVIEW_ALLOW): planned, forwarded, not inherited, validated
# ---------------------------------------------------------------------------
WAIVER_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run \
   pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING)
check "waiver dry run: planned command carries PRE_REVIEW_ALLOW" \
   grep -Eq 'pre-review +heavy=yes gmake pre-review BASE=main PRE_REVIEW_ALLOW=MASKING$' <<<"$WAIVER_PLAN"
WAIVER_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run \
   pre-review:PRE_REVIEW_ALLOW=MASKING,SPARK_X)
check "waiver dry run: list passed space-separated, quoted" \
   grep -qF "gmake pre-review PRE_REVIEW_ALLOW='MASKING SPARK_X'" <<<"$WAIVER_PLAN"
WAIVER_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run pre-review:BASE=main)
check "legacy request pre-review:BASE=main: unchanged command" \
   grep -Eq 'pre-review +heavy=yes gmake pre-review BASE=main$' <<<"$WAIVER_PLAN"

rm -f "$STATE/argstep.log"
export PRE_REVIEW_ALLOW=ENVONLY_NOT_FORWARDED
gate argstep:BASE=main:PRE_REVIEW_ALLOW=MASKING
unset PRE_REVIEW_ALLOW
check "waiver run: exit 0" [ "$RC" -eq 0 ]
check "waiver run: step receives the request argument" \
   grep -qF "args=BASE=main PRE_REVIEW_ALLOW=MASKING" "$STATE/argstep.log"
check "waiver run: the caller's environment is not forwarded" \
   grep -qx "env=unset args=BASE=main PRE_REVIEW_ALLOW=MASKING" "$STATE/argstep.log"
check "waiver run: waiver line in the table" \
   grep -q "^waiver: argstep BASE=main PRE_REVIEW_ALLOW=MASKING " <<<"$OUT"
check "waiver run: the command is in the .meta" \
   grep -q "^command=bash .*argstep.sh stub BASE=main PRE_REVIEW_ALLOW=MASKING$" "$STATE/argstep.meta"

export PRE_REVIEW_ALLOW=EXPORTED_ONLY
gate argstep
unset PRE_REVIEW_ALLOW
check "env only: exit 0" [ "$RC" -eq 0 ]
check "env only: exported PRE_REVIEW_ALLOW is NOT received" \
   grep -qx "env=unset args=" "$STATE/argstep.log"
check "env only: no waiver line" [ -z "$(grep '^waiver' <<<"$OUT" || true)" ]

gate argstep:PRE_REVIEW_ALLOW='masking;rm'
check "invalid waiver value: exit 2" [ "$RC" -eq 2 ]
check "invalid waiver value: message" grep -q "invalid PRE_REVIEW_ALLOW 'masking;rm'" "$T/err"
gate argstep:FOO=1
check "unknown argument: exit 2" [ "$RC" -eq 2 ]
check "unknown argument: message" grep -q "unknown argument 'FOO'" "$T/err"
gate argstep:BASE=main:BASE=dev
check "argument given twice: exit 2" [ "$RC" -eq 2 ]
gate ok-step:PRE_REVIEW_ALLOW=MASKING
check "argument on a step without one: exit 2" [ "$RC" -eq 2 ]

# ---------------------------------------------------------------------------
# Result contract: a refused run writes no .rc; a failed .rc write is never silent
# ---------------------------------------------------------------------------
echo change >>"$DEV/README"
gate dirty-probe
check "refusal (dirty): exit 2" [ "$RC" -eq 2 ]
check "refusal (dirty): no .rc" [ ! -e "$STATE/dirty-probe.rc" ]
check "refusal (dirty): no .meta" [ ! -e "$STATE/dirty-probe.meta" ]
git -C "$DEV" checkout -q -- README

# ---------------------------------------------------------------------------
# Tracked-tree check: only an unstaged .serena/project.yml is tolerated (with a warning)
# ---------------------------------------------------------------------------
WARN="local-gate: WARNING: .serena/project.yml is modified in the checkout (tracked, rewritten by Serena);"
WARN+=" no gate step reads it, the run goes on"
gate ok-step
check "clean tree: exit 0" [ "$RC" -eq 0 ]
check "clean tree: no Serena warning" bash -c "! grep -q 'project.yml is modified' '$T/err'"
echo "serena edit" >>"$DEV/.serena/project.yml"
gate ok-step
check "serena only: exit 0" [ "$RC" -eq 0 ]
check "serena only: the step ran" has_row ok-step 0 "$SHA12"
check "serena only: warning names the file, exact line" grep -Fxq "$WARN" "$T/err"
echo change >>"$DEV/README"
gate ok-step
check "serena and another file: exit 2" [ "$RC" -eq 2 ]
check "serena and another file: refusal message" grep -q "uncommitted tracked changes" "$T/err"
git -C "$DEV" checkout -q -- README
git -C "$DEV" checkout -q -- .serena/project.yml
echo change >>"$DEV/README"
gate ok-step
check "other file only: exit 2" [ "$RC" -eq 2 ]
check "other file only: refusal message" grep -q "uncommitted tracked changes" "$T/err"
git -C "$DEV" checkout -q -- README

mkdir -p "$STATE/ok-step.rc.tmp"
gate ok-step
check "rc write failure: exit 1" [ "$RC" -eq 1 ]
check "rc write failure: message" grep -q "cannot write $STATE/ok-step.rc" "$T/err"
rm -rf "$STATE/ok-step.rc.tmp"

# ---------------------------------------------------------------------------
# Signals: a step is relayed the signal and recorded with 128+N; the table is partial
# ---------------------------------------------------------------------------
wait_file() { # $1: file  (bounded wait, 10 s)
   local _
   for _ in $(seq 1 100); do
      [ -s "$1" ] && return 0
      sleep 0.1
   done
   return 1
}

rm -f "$STATE/long-started.txt" "$STATE/long.pid" "$STATE/long-step."* "$STATE/ok-step."*
# Job control keeps SIGINT unignored for the background driver (bash ignores it for async jobs otherwise)
set -m
(cd "$DEV" && exec bash "$SCRIPT" long-step ok-step) >"$T/term.out" 2>"$T/term.err" &
TPID=$!
set +m
check "SIGTERM: the step started" wait_file "$STATE/long-started.txt"
kill -TERM "$TPID"
set +e
wait "$TPID"
TRC=$?
set -e
check "SIGTERM: driver exits 1" [ "$TRC" -eq 1 ]
check "SIGTERM: step .rc is 143" [ "$(cat "$STATE/long-step.rc")" = 143 ]
check "SIGTERM: step .meta completed (end)" grep -q '^end=' "$STATE/long-step.meta"
check "SIGTERM: table row RC 143" grep -Eq '^long-step +\| +143 \|' "$T/term.out"
check "SIGTERM: the step not reached is listed" grep -q "not run: ok-step" "$T/term.err"
check "SIGTERM: ok-step never started (no .rc)" [ ! -e "$STATE/ok-step.rc" ]
check "SIGTERM: stderr names the signal" grep -q "interrupted by SIGTERM during long-step" "$T/term.err"

rm -f "$STATE/long-started.txt" "$STATE/long.pid"
set -m
(cd "$DEV" && exec bash "$SCRIPT" long-step) >"$T/int.out" 2>"$T/int.err" &
IPID=$!
set +m
check "SIGINT: the step started" wait_file "$STATE/long-started.txt"
kill -INT "$IPID"
set +e
wait "$IPID"
IRC=$?
set -e
check "SIGINT: driver exits 1" [ "$IRC" -eq 1 ]
check "SIGINT: step .rc is 130" [ "$(cat "$STATE/long-step.rc")" = 130 ]
check "SIGINT: table row RC 130" grep -Eq '^long-step +\| +130 \|' "$T/int.out"

# ---------------------------------------------------------------------------
# Heavy step under a signal: the signal reaches the descendants (a sleep that ignores TERM, INT and
# HUP), the heavy lock stays held until the last descendant ends, and the .rc comes after them
# ---------------------------------------------------------------------------
lock_held() { ! flock -n "$REMOTE_GATE_HEAVY_LOCK" true; }
lock_free() { flock -n "$REMOTE_GATE_HEAVY_LOCK" true; }
descendant_gone() { # $1: pid (a zombie left by an init that does not reap counts as gone)
   ! kill -0 "$1" 2>/dev/null || grep -q '^State:.*Z' "/proc/$1/status" 2>/dev/null
}

heavy_case() { # $1: signal name  $2: RC expected for the step
   local sig=$1 want=$2 tpid dpid ppid trc
   rm -f "$STATE/tree-started.txt" "$STATE/tree.pid" "$STATE/plain.pid" "$STATE/heavy-tree."*
   set -m
   (cd "$DEV" && exec bash "$SCRIPT" heavy-tree) >"$T/h.out" 2>"$T/h.err" &
   tpid=$!
   set +m
   check "heavy $sig: the step started" wait_file "$STATE/tree-started.txt"
   check "heavy $sig: the heavy lock is held while the step runs" lock_held
   dpid=$(cat "$STATE/tree.pid")
   ppid=$(cat "$STATE/plain.pid")
   kill -"$sig" "$tpid"
   sleep 1
   # 1 s after the signal, well before the 3 s grace delay: the relayed signal has ended the plain
   # descendant (a driver that signals only the step would leave it until the SIGKILL)
   check "heavy $sig: the plain descendant ended on the relayed signal" descendant_gone "$ppid"
   check "heavy $sig: the lock stays held while the other descendant lives (grace delay)" lock_held
   set +e
   wait "$tpid"
   trc=$?
   set -e
   check "heavy $sig: driver exits 1" [ "$trc" -eq 1 ]
   check "heavy $sig: step .rc is $want" [ "$(cat "$STATE/heavy-tree.rc")" = "$want" ]
   check "heavy $sig: step .meta completed (end)" grep -q '^end=' "$STATE/heavy-tree.meta"
   check "heavy $sig: descendant ended (killed after the grace delay)" descendant_gone "$dpid"
   check "heavy $sig: heavy lock free once the descendant ended" lock_free
}

heavy_case TERM 143
heavy_case INT 130
heavy_case HUP 129

# A signal that lands after the driver reaped a step does not rewrite its result: the step keeps its own
# RC (one .rc, one row) and the driver stops before the next step
rm -f "$STATE/ok-step."* "$STATE/bad-step."*
export LOCAL_GATE_TEST_SIGNAL_AFTER_REAP=TERM
gate ok-step bad-step
unset LOCAL_GATE_TEST_SIGNAL_AFTER_REAP
check "reap race: exit 1 (the run stops after the signal)" [ "$RC" -eq 1 ]
check "reap race: ok-step keeps its own RC 0, not 143" [ "$(cat "$STATE/ok-step.rc")" = 0 ]
check "reap race: ok-step has one row, RC 0" [ "$(grep -c '^ok-step ' <<<"$OUT")" -eq 1 ]
check "reap race: ok-step row RC 0 at the tested HEAD" has_row ok-step 0 "$SHA12"
check "reap race: ok-step .meta completed (end)" grep -q '^end=' "$STATE/ok-step.meta"
check "reap race: bad-step not run (no .rc)" [ ! -e "$STATE/bad-step.rc" ]
check "reap race: stderr: stopped between two steps" grep -q "interrupted by SIGTERM between two steps" "$T/err"
check "reap race: stderr: bad-step not run" grep -q "not run: bad-step" "$T/err"

# Test hooks without the opt-in (LOCAL_GATE_TEST_HOOKS unset) are ignored, each one named on stderr.
# The signal case runs a copy of the driver and of the fixture table in $NEG (the driver reads its
# table next to itself), because without the opt-in the fixture table is ignored too.
NEG=$T/neg
mkdir -p "$NEG"
cp "$SCRIPT" "$HERE/run_detached.py" "$NEG/"
cp "$T/steps.table" "$NEG/gate_steps.txt"
rm -f "$STATE/ok-step."*
set +e
OUT=$(cd "$DEV" && env -u LOCAL_GATE_TEST_HOOKS LOCAL_GATE_TEST_SIGNAL_AFTER_REAP=TERM \
   bash "$NEG/local_gate.sh" ok-step 2>"$T/err")
RC=$?
set -e
check "hook without opt-in: signal not sent (exit 0, not 143)" [ "$RC" -eq 0 ]
check "hook without opt-in: ok-step RC 0" [ "$(cat "$STATE/ok-step.rc")" = 0 ]
check "hook without opt-in: warning names LOCAL_GATE_TEST_SIGNAL_AFTER_REAP" \
   grep -q "LOCAL_GATE_TEST_SIGNAL_AFTER_REAP ignored" "$T/err"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "hook without opt-in: no interruption reported" \
   bash -c '! grep -q "interrupted by" "$1"' _ "$T/err"
unset LOCAL_GATE_TEST_HOOKS
gate --help
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "step table hook without opt-in: fixture table ignored (no ok-step listed)" \
   bash -c '! grep -q "^  ok-step " <<<"$1"' _ "$OUT"
check "step table hook without opt-in: warning names REMOTE_GATE_STEP_TABLE" \
   grep -q "REMOTE_GATE_STEP_TABLE ignored" "$T/err"
export LOCAL_GATE_TEST_HOOKS=1

# SIGKILL cannot be caught: the next run reports the step as lost (its .meta has no .rc)
rm -f "$STATE/long-started.txt" "$STATE/long.pid" "$STATE/long-step."*
set -m
(cd "$DEV" && exec bash "$SCRIPT" long-step) >"$T/kill.out" 2>"$T/kill.err" &
KPID=$!
set +m
check "SIGKILL: the step started" wait_file "$STATE/long-started.txt"
kill -KILL "$KPID"
set +e
wait "$KPID"
set -e
# the single quotes are intended: the inner bash expands its own positional parameters
# shellcheck disable=SC2016
check "SIGKILL: start record kept, no .rc" \
   bash -c '[ -f "$1" ] && [ ! -e "$2" ]' _ "$STATE/long-step.meta" "$STATE/long-step.rc"
kill "$(cat "$STATE/long.pid")" 2>/dev/null || true
gate ok-step
# A lost step fails the run that reports it (as on the remote gate): the run is not green with a
# step whose RC is unknown. The requested step itself passes, so the lost one is the only cause.
check "relaunch after SIGKILL: exit 1 (a lost step fails the run)" [ "$RC" -eq 1 ]
check "relaunch after SIGKILL: requested ok-step passed" has_row ok-step 0 "$SHA12"
check "relaunch after SIGKILL: lost row" \
   grep -Eq "^long-step \(lost\) +\| +lost \| +- \| local +\| $SHA12\$" <<<"$OUT"
check "relaunch after SIGKILL: stderr counts the lost step" grep -q "1 step(s) lost by an earlier run" "$T/err"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameter
check "relaunch after SIGKILL: no failed step (the loss is the cause)" \
   bash -c '! grep -q "step(s) failed" "$1"' _ "$T/err"

gate ok-step bad-step
check "lost step not requested stays visible on the next run" grep -q "^long-step (lost)" <<<"$OUT"

# ---------------------------------------------------------------------------
# Refusals before any launch: the state dir is held by another run; the start record cannot be written
# ---------------------------------------------------------------------------
rm -f "$STATE/ok-step."*
mkdir -p "$STATE"
(
   exec 9>"$STATE/.lock"
   flock 9
   echo held >"$T/lock-held"
   sleep 3
) &
HOLDER=$!
check "state lock: holder acquired it" wait_file "$T/lock-held"
gate ok-step
check "state lock held by another run: exit 2" [ "$RC" -eq 2 ]
check "state lock held by another run: message" grep -q "another local-gate run holds" "$T/err"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "state lock held by another run: no .rc, no .meta" \
   bash -c '[ ! -e "$1" ] && [ ! -e "$2" ]' _ "$STATE/ok-step.rc" "$STATE/ok-step.meta"
wait "$HOLDER"
rm -f "$T/lock-held"

mkdir -p "$STATE/ok-step.meta.tmp"
gate ok-step
check "start record not writable: exit 1" [ "$RC" -eq 1 ]
check "start record not writable: message, step not started" grep -q "ok-step not started" "$T/err"
check "start record not writable: no .rc" [ ! -e "$STATE/ok-step.rc" ]
rm -rf "$STATE/ok-step.meta.tmp"

# ---------------------------------------------------------------------------
# Detached run (--detach): refusals leave no run state; a run returns at once and reports the
# foreground table; a moved HEAD is refused; a killed pilot is reported dead, with the local message
# ---------------------------------------------------------------------------
wait_run() { # $1: run  $2: seconds  (tools/gate_detach.py wait): sets WRC and WOUT
   set +e
   WOUT=$(python3 "$HERE/gate_detach.py" wait "$1" --seconds "$2" 2>"$T/wait.err")
   WRC=$?
   set -e
}
ZERO_SHA=$(printf '0%.0s' $(seq 40))
SHA_ZEROS12=${ZERO_SHA:0:12}
# The SIGKILL case above leaves long-step as lost (a .meta without .rc): a lost step fails a run, so
# this section starts without it
rm -f "$STATE/long-step."*

gate --detach nope
check "detach unknown step: exit 2" [ "$RC" -eq 2 ]
check "detach unknown step: no run state" [ ! -e "$T/runs" ]
gate --detach --dry-run ok-step
check "detach with dry run: exit 2" [ "$RC" -eq 2 ]
check "detach with dry run: message" grep -q -- "--detach cannot be combined with --dry-run" "$T/err"
gate --detach --expect-sha "$SHA" ok-step
check "expect-sha with detach: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha "$SHA" --dry-run ok-step
check "expect-sha with dry run: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha abc ok-step
check "expect-sha malformed: exit 2" [ "$RC" -eq 2 ]
check "expect-sha malformed: message" grep -q "must be a full commit id" "$T/err"
gate --expect-sha
check "expect-sha without value: exit 2" [ "$RC" -eq 2 ]
check "refusals: no run state created" [ ! -e "$T/runs" ]

echo change >>"$DEV/README"
gate --detach ok-step
check "detach on a dirty checkout: exit 2" [ "$RC" -eq 2 ]
check "detach on a dirty checkout: message" grep -q "uncommitted tracked changes" "$T/err"
check "detach on a dirty checkout: no run state" [ ! -e "$T/runs" ]
git -C "$DEV" checkout -q -- README

rm -f "$T/lock-held2"
(
   exec 9>"$STATE/.lock"
   flock 9
   echo held >"$T/lock-held2"
   sleep 4
) &
HOLDER2=$!
check "detach state lock: holder acquired it" wait_file "$T/lock-held2"
gate --detach ok-step
check "detach, state dir held by another run: exit 2" [ "$RC" -eq 2 ]
check "detach, state dir held by another run: message" grep -q "another local-gate run holds" "$T/err"
check "detach, state dir held by another run: no run state" [ ! -e "$T/runs" ]
wait "$HOLDER2"
rm -f "$T/lock-held2"

# A moved HEAD (the frozen commit of a launch is not the checkout's): refused before any step
rm -f "$STATE/count.txt" "$STATE/count-step."*
gate --expect-sha "$ZERO_SHA" count-step
check "HEAD moved: exit 3" [ "$RC" -eq 3 ]
check "HEAD moved: message names both commits" \
   grep -qF "HEAD moved since the detached launch: launched at $SHA_ZEROS12, now $SHA12" "$T/err"
check "HEAD moved: no step launched" [ ! -e "$STATE/count.txt" ]
check "HEAD moved: no .rc" [ ! -e "$STATE/count-step.rc" ]

# The same commit frozen: the pilot path runs the steps as the foreground run does
gate --expect-sha "$SHA" ok-step
check "expect-sha of HEAD: exit 0" [ "$RC" -eq 0 ]
check "expect-sha of HEAD: row at the frozen commit" has_row ok-step 0 "$SHA12"

# Foreground reference table, then the detached run of the same steps
rm -f "$STATE/count.txt" "$STATE/count-step."*
gate ok-step count-step
check "foreground reference: exit 0" [ "$RC" -eq 0 ]
FG_REPORT=$OUT
rm -f "$STATE/count.txt"
START=$SECONDS
gate --detach ok-step count-step
ELAPSED=$((SECONDS - START))
RUN_D=$(sed -n 's/^state=accepted run=//p' <<<"$OUT")
check "detach: exit 0" [ "$RC" -eq 0 ]
check "detach: returns in under 5 s while the steps run" [ "$ELAPSED" -lt 5 ]
check "detach: first line state=accepted run=<32 hex>" \
   [ "$(head -1 <<<"$OUT")" = "state=accepted run=$RUN_D" ]
check "detach: run id is 32 hex" grep -Eqx '[0-9a-f]{32}' <<<"$RUN_D"
check "detach: wait hint names local-gate-wait" grep -qx "wait: gmake local-gate-wait RUN=$RUN_D" <<<"$OUT"
wait_run "$RUN_D" 0
check "detach: wait 0 while running: exit 10" [ "$WRC" -eq 10 ]
check "detach: wait 0 while running: state line only" [ "$WOUT" = "state=running run=$RUN_D" ]
wait_run "$RUN_D" 90
check "detach: wait to the end: exit 0" [ "$WRC" -eq 0 ]
check "detach: last line state=ok gate_rc=0" [ "$(tail -1 <<<"$WOUT")" = "state=ok run=$RUN_D gate_rc=0" ]
check "detach: each step launched once" [ "$(wc -l <"$STATE/count.txt")" -eq 1 ]
norm() { sed -E 's/\| +[0-9]+s \|/| Ns |/'; }
DET_REPORT=$(sed '$d' <<<"$WOUT")
check "detach: report is the foreground table (durations aside)" \
   [ "$(norm <<<"$DET_REPORT")" = "$(norm <<<"$FG_REPORT")" ]
wait_run "$RUN_D" 0
check "detach: a finished run is read again the same way" [ "$(tail -1 <<<"$WOUT")" = "state=ok run=$RUN_D gate_rc=0" ]

# make: the default command is unchanged; DETACH=1 adds --detach; the wait target reads the run
ROOT=$(cd "$HERE/.." && pwd)
MPLAN=$(make -n -C "$ROOT" local-gate LOCAL_ARGS="--dry-run ok-step" 2>/dev/null)
check "make default: the command is unchanged (no --detach)" \
   grep -qxF "bash tools/local_gate.sh --dry-run ok-step" <<<"$MPLAN"
MPLAN=$(make -n -C "$ROOT" local-gate DETACH=1 LOCAL_ARGS="ok-step" 2>/dev/null)
check "make DETACH=1: the command carries --detach" grep -qxF "bash tools/local_gate.sh --detach ok-step" <<<"$MPLAN"
set +e
MOUT=$(make -s -C "$ROOT" local-gate DETACH=yes LOCAL_ARGS=ok-step 2>&1)
MRC=$?
set -e
check "make DETACH=yes: exit 2" [ "$MRC" -eq 2 ]
check "make DETACH=yes: message" grep -q "DETACH must be 1 or empty" <<<"$MOUT"
set +e
MOUT=$(make -s -C "$ROOT" local-gate-wait RUN="$RUN_D" WAIT_SECONDS=0 2>&1)
MRC=$?
set -e
check "make local-gate-wait on a finished run: exit 0" [ "$MRC" -eq 0 ]
check "make local-gate-wait: last line is state=ok" [ "$(tail -1 <<<"$MOUT")" = "state=ok run=$RUN_D gate_rc=0" ]
set +e
MOUT=$(make -s -C "$ROOT" local-gate-wait 2>&1)
MRC=$?
set -e
check "make local-gate-wait without RUN: exit 2" [ "$MRC" -eq 2 ]

# A pilot SIGKILLed while its step runs: the wait reports dead (exit 11) with the local message
rm -f "$STATE/long-started.txt" "$STATE/long.pid" "$STATE/long-step."*
gate --detach long-step
RUN_K=$(sed -n 's/^state=accepted run=//p' <<<"$OUT")
check "pilot killed: the step started" wait_file "$STATE/long-started.txt"
PILOT_K=$(cat "$ACLIDA_GATE_RUNS/$RUN_K/pid")
KIDS_K=$(pgrep -P "$PILOT_K" || true)
kill -KILL "$PILOT_K"
wait_run "$RUN_K" 5
check "pilot killed: exit 11 (dead)" [ "$WRC" -eq 11 ]
check "pilot killed: last line state=dead" [ "$(tail -1 <<<"$WOUT")" = "state=dead run=$RUN_K" ]
check "pilot killed: local dead message" \
   grep -qxF "dead: pilote terminé sans résultat ; une étape locale peut encore tourner" <<<"$WOUT"
check "pilot killed: names the state dir for the .rc files" grep -qF "lire $STATE/<étape>.rc" <<<"$WOUT"
# shellcheck disable=SC2016 # the single quotes are intended: the inner bash expands its positional parameters
check "pilot killed: relaunch rule with the steps without .rc, not closing" \
   bash -c 'grep -qF "gmake local-gate DETACH=1 LOCAL_ARGS=\"<étapes sans .rc>\"" <<<"$1" \
      && ! grep -q remote-gate <<<"$1"' _ "$WOUT"
# clean up: stop the orphaned driver (it relays the signal to its step), and wait for its .rc, the last
# file it writes, so that no write races the removal of the test directory
for kid in $KIDS_K; do kill "$kid" 2>/dev/null || true; done
kill "$(cat "$STATE/long.pid" 2>/dev/null)" 2>/dev/null || true
check "pilot killed: the orphaned driver wrote its .rc" wait_file "$STATE/long-step.rc"
rm -f "$STATE/long-step."*

# ---------------------------------------------------------------------------
# F1: the state lock is taken by the launcher, before the run exists. Two launches at once: one run.
# The lock lives as long as the driver: a foreground run and a second launch are refused meanwhile.
# ---------------------------------------------------------------------------
state_free() { flock -n "$STATE/.lock" true; }
wait_state_free() { # bounded (5 s): the previous driver has released the state lock
   local _
   for _ in $(seq 1 50); do
      state_free && return 0
      sleep 0.1
   done
   return 1
}
check "F1 setup: previous state lock released" wait_state_free
rm -rf "$T/runs"
rm -f "$STATE/long-started.txt" "$STATE/long.pid" "$STATE/long-step."*
( cd "$DEV" && exec bash "$SCRIPT" --detach long-step ) >"$T/par1.out" 2>"$T/par1.err" &
P1=$!
( cd "$DEV" && exec bash "$SCRIPT" --detach long-step ) >"$T/par2.out" 2>"$T/par2.err" &
P2=$!
set +e
wait "$P1"
R1=$?
wait "$P2"
R2=$?
set -e
ACC=$(grep -l "^state=accepted" "$T/par1.out" "$T/par2.out" 2>/dev/null | wc -l)
check "F1 parallel: exactly one launch accepted" [ "$ACC" -eq 1 ]
if grep -q "^state=accepted" "$T/par1.out"; then
   LOSE_RC=$R2
   LOSE_ERR=$T/par2.err
   RUN_P=$(sed -n 's/^state=accepted run=//p' "$T/par1.out")
else
   LOSE_RC=$R1
   LOSE_ERR=$T/par1.err
   RUN_P=$(sed -n 's/^state=accepted run=//p' "$T/par2.out")
fi
check "F1 parallel: the other launch exit 2" [ "$LOSE_RC" -eq 2 ]
check "F1 parallel: the other launch names the held lock" \
   grep -qF "another local-gate run holds $STATE/.lock: wait for it to end" "$LOSE_ERR"
check "F1 parallel: one run directory only" [ "$(find "$T/runs" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ]
check "F1 parallel: the step started (the winner runs)" wait_file "$STATE/long-started.txt"

gate ok-step
check "F1 foreground run refused while the detached run lives: exit 2" [ "$RC" -eq 2 ]
check "F1 foreground run refused: message" grep -qF "another local-gate run holds" "$T/err"
gate --detach ok-step
check "F1 second detach refused while the run lives: exit 2" [ "$RC" -eq 2 ]
check "F1 second detach refused: still one run directory" [ "$(find "$T/runs" -mindepth 1 -maxdepth 1 | wc -l)" -eq 1 ]

# SIGKILL of the pilot alone: its driver lives on and keeps the lock
PILOT_P=$(cat "$ACLIDA_GATE_RUNS/$RUN_P/pid")
KIDS_P=$(pgrep -P "$PILOT_P" || true)
kill -KILL "$PILOT_P"
sleep 1
gate --detach ok-step
check "F1 pilot SIGKILLed, driver alive: lock still held, launch refused: exit 2" [ "$RC" -eq 2 ]

# The driver ends (it relays the signal to its step): the lock is freed, a new launch is accepted
for kid in $KIDS_P; do kill "$kid" 2>/dev/null || true; done
kill "$(cat "$STATE/long.pid" 2>/dev/null)" 2>/dev/null || true
check "F1 driver ended: its step .rc written" wait_file "$STATE/long-step.rc"
check "F1 driver ended: state lock free (its copy closed at exit)" wait_state_free
gate --detach ok-step
check "F1 after the end: a new launch is accepted: exit 0" [ "$RC" -eq 0 ]
RUN_N=$(sed -n 's/^state=accepted run=//p' <<<"$OUT")
wait_run "$RUN_N" 90
check "F1 after the end: the new run ends ok" [ "$(tail -1 <<<"$WOUT")" = "state=ok run=$RUN_N gate_rc=0" ]
check "F1 after the end: the new run has its own run directory" [ -d "$ACLIDA_GATE_RUNS/$RUN_N" ]
check "F1 after the end: the state lock is free again" wait_state_free

# --lock-fd is internal: with --expect-sha only, a descriptor of 3 or more that is the state lock
gate --lock-fd 5 ok-step
check "lock-fd without expect-sha: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha "$SHA" --lock-fd abc ok-step
check "lock-fd malformed: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha "$SHA" --lock-fd 2 ok-step
check "lock-fd below 3: exit 2" [ "$RC" -eq 2 ]
gate --detach --expect-sha "$SHA" --lock-fd 5 ok-step
check "lock-fd with detach: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha "$SHA" --dry-run --lock-fd 5 ok-step
check "lock-fd with dry run: exit 2" [ "$RC" -eq 2 ]
gate --expect-sha "$SHA" --lock-fd 99 ok-step
check "lock-fd not an open descriptor: exit 2" [ "$RC" -eq 2 ]
exec 77>"$T/other.lock"
gate --expect-sha "$SHA" --lock-fd 77 ok-step
check "lock-fd of another file: exit 2" [ "$RC" -eq 2 ]
check "lock-fd of another file: message" grep -qF "is not the lock" "$T/err"
exec 77>&-
exec 78>"$STATE/.lock"
gate --expect-sha "$SHA" --lock-fd 78 ok-step
check "lock-fd of this state lock, pilot path: exit 0" [ "$RC" -eq 0 ]
check "lock-fd of this state lock, pilot path: row at the frozen commit" has_row ok-step 0 "$SHA12"
exec 78>&-

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "local gate self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "local gate self-test: all $CASES checks passed"
