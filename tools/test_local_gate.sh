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
env-step|no||printf '%s|%s|%s\n' "${COLORFGBG-unset}" "$( [ -t 0 ] && echo tty || echo notty )" "$REMOTE_GATE_STATE" > "$REMOTE_GATE_STATE/env.txt"
session-step|no||python3 -c 'import os, sys; open(sys.argv[1], "w").write(str(os.getsid(0)))' "$REMOTE_GATE_STATE/sid.txt"
pre-review|yes|BASE|echo pre-review-stub
preset pair ok-step env-step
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
set +e
OUT=$(cd "$DEV" && PATH="$NOFLOCK_BIN" bash "$SCRIPT" ok-step 2>"$T/err")
RC=$?
set -e
check "no flock, light step: exit 0" [ "$RC" -eq 0 ]
rm -f "$STATE/heavy-step.rc"
set +e
OUT=$(cd "$DEV" && PATH="$NOFLOCK_BIN" bash "$SCRIPT" heavy-step 2>"$T/err")
RC=$?
set -e
check "no flock, heavy step: exit 2" [ "$RC" -eq 2 ]
check "no flock, heavy step: names the missing tool" grep -q "local-gate: flock not found" "$T/err"
check "no flock, heavy step: not run" [ ! -e "$STATE/heavy-step.rc" ]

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
   [ "$ORDER" = "build-dev build-style-dev build-style-release build-release test-cli e2e prove prove-diff-common prove-diff-style prove-diff-reflow prove-diff-layout prove-diff-aclida-terminal prove-diff-cli prove-diff-docgen flow coverage reqs pot dco pre-review " ]
check "closing (real table) pre-review gets BASE=main" \
   grep -Eq 'pre-review +heavy=yes gmake pre-review BASE=main$' <<<"$CLOSING_PLAN"
check "driver and remote gate read the same table" \
   bash -c "grep -q gate_steps.txt '$SCRIPT' && grep -q gate_steps.txt '$HERE/remote_gate.sh'"

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "local gate self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "local gate self-test: all $CASES checks passed"
