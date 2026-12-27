#!/usr/bin/env bash
# test_remote_gate.sh - self-test of tools/remote_gate.sh against a fake host.
#
# The fake host is a local shim for ssh (it runs the last argument with bash and
# HOME pointing to a fixture directory), a fixture bare repo, a fixture shared clone
# and fixture sibling checkouts. Fake step commands come from a test-only step table
# (REMOTE_GATE_STEP_TABLE). Nothing touches the network or the real hosts.
#
# Usage: tools/test_remote_gate.sh        (also: gmake test-remote-gate)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SCRIPT=$HERE/remote_gate.sh
T=$(mktemp -d "${TMPDIR:-/tmp}/remote-gate-test.XXXXXX")
LIVE_PID=""
SPARE_PID=""
stop_live() { # kills the fixture runner and the spare process, if any (test fixtures only)
   local p kids
   for p in "$LIVE_PID" "$SPARE_PID"; do
      [ -n "$p" ] || continue
      # the runner first: killing its sleep first would let it run on and remove its pid file
      kids=$(pgrep -P "$p" || true)
      kill "$p" 2>/dev/null || true
      # shellcheck disable=SC2086
      [ -z "$kids" ] || kill $kids 2>/dev/null || true
      wait "$p" 2>/dev/null || true
   done
   LIVE_PID=""
   SPARE_PID=""
}
cleanup() { stop_live; rm -rf "$T"; }
trap cleanup EXIT

FIX=$T/home
DEV=$T/dev
BARE=$FIX/git/aclida-next.git
SHARED=$FIX/workspaces/aclida-next
FAILS=0
CASES=0

# The fixture host inherits this shell's environment (the ssh shim passes it on): an operator's proof
# settings must not reach the cases, or the prove step would archive somewhere else than the fixture.
unset PROOF_CACHE PROOF_CACHE_DIR REMOTE_GATE_PROOF_ARCHIVES_KEEP
export FIXTURE_HOME=$FIX
export SSH_SHIM_LOG=$T/ssh.log
export SSH_SHIM_FAIL=$T/ssh.fail
export SSH_SHIM_GRAB=$T/ssh.grab
export SSH_SHIM_GRAB_LOCK=$T/home/remote-gate/tools-remote-gate/.lock
export REMOTE_GATE_SSH=$T/bin/ssh
export REMOTE_GATE_POLL_SECONDS=0.2
export REMOTE_GATE_STEP_TABLE=$T/steps.table
# Never contend with real heavy jobs on this machine: the fixture host has its own lock.
export REMOTE_GATE_HEAVY_LOCK=$T/heavy.lock
export REMOTE_GATE_SHARED_LOCK=$T/shared.lock
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
export GIT_CONFIG_NOSYSTEM=1
# A terminal colour hint the steps must not see (libs/style tests read it): the runner removes it.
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

# gate [args...]: run the script in $DEV; sets RC, OUT (stdout), ERR (stderr)
gate() {
   set +e
   OUT=$(cd "$DEV" && bash "$SCRIPT" "$@" 2>"$T/err")
   RC=$?
   set -e
}

has_row() { # step rc host sha12: a table row
   grep -Eq "^$1 +\| +$2 \| +[0-9]+s \| $3 +\| $4\$" <<<"$OUT"
}

ssh_calls() { wc -l <"$SSH_SHIM_LOG"; }

# ---------------------------------------------------------------------------
# Fixture: ssh shim, step table, dev repo with siblings
# ---------------------------------------------------------------------------
mkdir -p "$T/bin" "$FIX/workspaces" "$DEV"
: >"$SSH_SHIM_LOG"
cat >"$T/bin/ssh" <<'EOF'
#!/usr/bin/env bash
# ssh stand-in for the self-test: logs the call, runs the last argument locally with bash.
# While $SSH_SHIM_FAIL exists, a call whose script contains one of its lines fails like a dead link.
printf '%s\n' "$*" >>"$SSH_SHIM_LOG"
# While $SSH_SHIM_GRAB exists, a call whose script contains one of its lines first has a fixture
# process hold flock on $SSH_SHIM_GRAB_LOCK for 4 s ($SSH_SHIM_GRAB.held marks it as held).
for last; do :; done
dec=$(sed -n "s/.*printf '%s' '\([^']*\)'.*/\1/p" <<<"$last" | base64 -d 2>/dev/null || true)
if [ -s "$SSH_SHIM_FAIL" ] && grep -qF -f "$SSH_SHIM_FAIL" <<<"$dec"; then exit 255; fi
if [ -s "$SSH_SHIM_GRAB" ] && grep -qF -f "$SSH_SHIM_GRAB" <<<"$dec"; then
   (flock "$SSH_SHIM_GRAB_LOCK" sh -c 'touch "$0"; sleep 4' "$SSH_SHIM_GRAB.held" </dev/null >/dev/null 2>&1 &)
   while [ ! -e "$SSH_SHIM_GRAB.held" ]; do sleep 0.05; done
fi
HOME="$FIXTURE_HOME" exec bash -c "$last"
EOF
chmod +x "$T/bin/ssh"

cat >"$T/steps.table" <<'EOF'
build-dev|yes||printf 'built\n' > built.txt
ok-step|no||true
bad-step|no||exit 3
count-step|no||echo run >> "$FIXTURE_HOME/count.txt"
pre-review|yes|BASE|echo pre-review-stub
live-step|no||true
after-step|no||[ ! -e "$FIXTURE_HOME/remote-gate/tools-remote-gate/live-step.pid" ]
swap-step|no||printf 'run=intruder-run\nsha=x\nstarted=0\n' > "$HOME/remote-gate/tools-remote-gate/.owner"; touch -d '2 hours ago' "$HOME/remote-gate/tools-remote-gate/.owner"
grab-step|no||(flock "$HOME/remote-gate/tools-remote-gate/.lock" sh -c 'touch "$HOME/grabbed"; sleep 6' </dev/null >/dev/null 2>&1 &); while [ ! -e "$HOME/grabbed" ]; do sleep 0.05; done
EOF
# hold-step: raises the poll failure, then keeps running; flash-step: ends right after it
{
   printf 'hold-step|no||printf "state poll\\n" > %s; sleep 4\n' "$SSH_SHIM_FAIL"
   printf 'flash-step|no||sleep 1; printf "state poll\\n" > %s\n' "$SSH_SHIM_FAIL"
} >>"$T/steps.table"
# 2a/2c/env fixtures: env-step reports the environment a step gets; the per-crate prove-diff rows
# fail or pass on their own; flow is the real command line of gate_steps.txt
cat >>"$T/steps.table" <<'EOF'
env-step|no||echo "${COLORFGBG-unset}|$REMOTE_GATE_STATE|${REMOTE_GATE_SLUG-}" > "$FIXTURE_HOME/env.txt"
prove-diff-cli|no||exit 1
prove-diff-common|no||true
flow|no||tools/ci/run_prove_flow.sh "$REMOTE_GATE_STATE/prove-flow.txt"
preset closing build-dev
EOF
# argstep echoes the environment it gets and its arguments (the fake host inherits this shell's
# environment, so the runner must unset an exported PRE_REVIEW_ALLOW itself)
cat >"$T/argstep.sh" <<'EOF'
#!/usr/bin/env bash
# self-test fixture: echo the environment and the request arguments (after the 'stub' placeholder)
shift
echo "env=${PRE_REVIEW_ALLOW-unset} args=$*" | tee -a "$REMOTE_GATE_STATE/argruns.txt"
EOF
printf 'argstep|no|BASE,PRE_REVIEW_ALLOW|bash %s stub\n' "$T/argstep.sh" >>"$T/steps.table"

for n in umwi termicap; do
   mkdir -p "$FIX/workspaces/$n"
   git -C "$FIX/workspaces/$n" init -q -b main
   git -C "$FIX/workspaces/$n" commit -q --allow-empty -m "$n pin"
done
PIN_UMWI=$(git -C "$FIX/workspaces/umwi" rev-parse HEAD)
PIN_TERMI=$(git -C "$FIX/workspaces/termicap" rev-parse HEAD)

git -C "$DEV" init -q -b main
mkdir -p "$DEV/tools/ci"
cat >"$DEV/tools/ci/siblings.txt" <<EOF
# fixture pins
umwi|https://invalid.example/umwi.git|$PIN_UMWI
termicap|https://invalid.example/termicap.git|$PIN_TERMI
EOF
echo base >"$DEV/README"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "chore: fixture main"
git -C "$DEV" checkout -q -b tools/remote-gate
echo a >"$DEV/a.txt"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "feat: a"
git -C "$DEV" checkout -q main

# ---------------------------------------------------------------------------
# Case 0: missing bare repo is created; missing shared clone is exit 3
# ---------------------------------------------------------------------------
gate tester@fakehost tools/remote-gate build-dev
check "missing shared clone: exit 3" [ "$RC" -eq 3 ]
check "missing shared clone: message" grep -q "shared clone missing" "$T/err"
check "missing bare repo: created over ssh" [ -d "$BARE" ]
check "push before the host check: branch on the bare repo" \
   [ "$(git -C "$BARE" rev-parse --verify -q refs/heads/tools/remote-gate)" = "$(git -C "$DEV" rev-parse tools/remote-gate)" ]

git clone -q --branch main "$BARE" "$SHARED"
mkdir -p "$SHARED/libs/cli/alire" "$SHARED/libs/cli/tests" "$SHARED/.proof-cache"
echo lock-cli >"$SHARED/libs/cli/alire/alire.lock"
echo lock-tests >"$SHARED/libs/cli/tests/alire.lock"
echo vc >"$SHARED/.proof-cache/vc"

# ---------------------------------------------------------------------------
# Case 1: push, worktree creation, lock copy, cache seed, heavy step, table
# ---------------------------------------------------------------------------
C1=$(git -C "$DEV" rev-parse tools/remote-gate)
WT=$FIX/workspaces/aclida-tools-remote-gate
gate tester@fakehost tools/remote-gate build-dev
check "push+worktree: exit 0" [ "$RC" -eq 0 ]
check "push+worktree: table row" has_row build-dev 0 tester@fakehost "${C1:0:12}"
check "push+worktree: main pushed" \
   [ "$(git -C "$BARE" rev-parse refs/heads/main)" = "$(git -C "$DEV" rev-parse main)" ]
check "push+worktree: worktree at the commit" [ "$(git -C "$WT" rev-parse HEAD)" = "$C1" ]
check "2b: no alire.lock copied (nested crate)" [ ! -e "$WT/libs/cli/alire/alire.lock" ]
check "2b: no alire.lock copied (crate root)" [ ! -e "$WT/libs/cli/tests/alire.lock" ]
check "2b: no copy reported" [ -z "$(grep 'copied ' "$T/err" || true)" ]
check "push+worktree: .proof-cache seeded" [ -f "$WT/.proof-cache/vc" ]
check "push+worktree: step ran in the worktree" [ -f "$WT/built.txt" ]
check "push+worktree: step log on the host" grep -q "== build-dev at $C1" "$FIX/remote-gate/tools-remote-gate/build-dev.log"
check "push+worktree: rc file written" [ "$(cat "$FIX/remote-gate/tools-remote-gate/build-dev.rc")" = 0 ]
check "push+worktree: heavy step took the heavy lock" [ -f "$REMOTE_GATE_HEAVY_LOCK" ]

# ---------------------------------------------------------------------------
# Case 2: reuse the worktree, reset to a new commit, re-run the step
# ---------------------------------------------------------------------------
git -C "$DEV" checkout -q tools/remote-gate
echo b >"$DEV/b.txt"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "feat: b"
C2=$(git -C "$DEV" rev-parse HEAD)
git -C "$DEV" checkout -q main
gate tester@fakehost tools/remote-gate build-dev
check "reuse: exit 0" [ "$RC" -eq 0 ]
check "reuse: reset to the new commit" [ "$(git -C "$WT" rev-parse HEAD)" = "$C2" ]
check "reuse: table shows the new commit" has_row build-dev 0 tester@fakehost "${C2:0:12}"
check "reuse: worktree reported as reused" grep -q "reused worktree" "$T/err"

# ---------------------------------------------------------------------------
# Case 3: sibling pin mismatch is exit 3; siblings and worktree untouched
# ---------------------------------------------------------------------------
git -C "$FIX/workspaces/umwi" commit -q --allow-empty -m drift
UMWI_NOW=$(git -C "$FIX/workspaces/umwi" rev-parse HEAD)
gate tester@fakehost tools/remote-gate build-dev
check "pin mismatch: exit 3" [ "$RC" -eq 3 ]
check "pin mismatch: message" grep -q "sibling umwi: host $UMWI_NOW != pin $PIN_UMWI" "$T/err"
check "pin mismatch: sibling not touched" [ "$(git -C "$FIX/workspaces/umwi" rev-parse HEAD)" = "$UMWI_NOW" ]
check "pin mismatch: worktree not moved" [ "$(git -C "$WT" rev-parse HEAD)" = "$C2" ]
git -C "$FIX/workspaces/umwi" reset -q --hard "$PIN_UMWI"

# ---------------------------------------------------------------------------
# Case 4: unknown step is exit 2 before any push or ssh call
# ---------------------------------------------------------------------------
git -C "$DEV" branch -q probe main
calls_before=$(ssh_calls)
gate tester@fakehost probe bogus-step
check "unknown step: exit 2" [ "$RC" -eq 2 ]
check "unknown step: message" grep -q "unknown step 'bogus-step'" "$T/err"
check "unknown step: no branch pushed" \
   [ -z "$(git -C "$BARE" for-each-ref refs/heads/probe)" ]
check "unknown step: no ssh call" [ "$(ssh_calls)" = "$calls_before" ]
gate tester@fakehost tools/remote-gate build-dev:BASE=main
check "argument on a step without one: exit 2" [ "$RC" -eq 2 ]
gate tester@fakehost tools/remote-gate 'pre-review:BASE=a;rm'
check "invalid argument value: exit 2" [ "$RC" -eq 2 ]

# ---------------------------------------------------------------------------
# Case 5: result aggregation: one RC 0, one RC 3, table and exit 1
# ---------------------------------------------------------------------------
gate tester@fakehost tools/remote-gate ok-step bad-step build-dev
check "aggregation: exit 1" [ "$RC" -eq 1 ]
check "aggregation: ok-step row" has_row ok-step 0 tester@fakehost "${C2:0:12}"
check "aggregation: bad-step row" has_row bad-step 3 tester@fakehost "${C2:0:12}"
check "aggregation: build-dev still ran after the failure" has_row build-dev 0 tester@fakehost "${C2:0:12}"
check "aggregation: summary on stderr" grep -q "1 of 3 step(s) failed" "$T/err"

# ---------------------------------------------------------------------------
# Case 6: step argument is passed to the command
# ---------------------------------------------------------------------------
gate tester@fakehost tools/remote-gate pre-review:BASE=main
check "pre-review:BASE=main: exit 0" [ "$RC" -eq 0 ]
check "pre-review:BASE=main: argument in the command" \
   grep -q "pre-review-stub BASE=main" "$FIX/remote-gate/tools-remote-gate/pre-review.log"

# ---------------------------------------------------------------------------
# Case 7: --resume reuses a same-commit result, re-runs for a new commit
# ---------------------------------------------------------------------------
rm -f "$FIX/count.txt"
gate tester@fakehost tools/remote-gate count-step
check "resume setup: first run exit 0" [ "$RC" -eq 0 ]
check "resume setup: count-step ran once" [ "$(wc -l <"$FIX/count.txt")" -eq 1 ]
gate --resume tester@fakehost tools/remote-gate count-step
check "resume same commit: exit 0" [ "$RC" -eq 0 ]
check "resume same commit: not re-run" [ "$(wc -l <"$FIX/count.txt")" -eq 1 ]
check "resume same commit: reuse reported" grep -q "reused count-step" "$T/err"
git -C "$DEV" checkout -q tools/remote-gate
echo c >"$DEV/c.txt"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "feat: c"
C3=$(git -C "$DEV" rev-parse HEAD)
git -C "$DEV" checkout -q main
gate --resume tester@fakehost tools/remote-gate count-step
check "resume new commit: re-run" [ "$(wc -l <"$FIX/count.txt")" -eq 2 ]
check "resume new commit: table shows the new commit" has_row count-step 0 tester@fakehost "${C3:0:12}"

# ---------------------------------------------------------------------------
# Case 8: --dry-run makes no remote change and runs no ssh
# ---------------------------------------------------------------------------
refs_before=$(git -C "$BARE" for-each-ref)
wt_before=$(git -C "$WT" rev-parse HEAD)
calls_before=$(ssh_calls)
gate --dry-run tester@fakehost tools/remote-gate build-dev ok-step
check "dry-run: exit 0" [ "$RC" -eq 0 ]
check "dry-run: plan printed" grep -q "DRY RUN" <<<"$OUT"
check "dry-run: plan lists the commands" grep -q "build-dev .*printf 'built" <<<"$OUT"
check "dry-run: plan lists the siblings" grep -q "umwi" <<<"$OUT"
check "dry-run: no ssh call" [ "$(ssh_calls)" = "$calls_before" ]
check "dry-run: bare repo unchanged" [ "$refs_before" = "$(git -C "$BARE" for-each-ref)" ]
check "dry-run: worktree unchanged" [ "$wt_before" = "$(git -C "$WT" rev-parse HEAD)" ]

# ---------------------------------------------------------------------------
# Case 8b (F1): a slug reservation held by a live run refuses a second run; nothing is touched
# ---------------------------------------------------------------------------
OWN=$FIX/remote-gate/tools-remote-gate/.owner
CUR=$(git -C "$DEV" rev-parse tools/remote-gate)
printf 'run=other-run\nsha=%s\nstarted=0\n' "$CUR" >"$OWN"
wt_before=$(git -C "$WT" rev-parse HEAD)
rc_before=$(cat "$FIX/remote-gate/tools-remote-gate/build-dev.rc")
gate tester@fakehost tools/remote-gate build-dev
check "live reservation: second run refused with exit 3" [ "$RC" -eq 3 ]
check "live reservation: message names the owner run and commit" \
   grep -q "run other-run holds it for ${CUR:0:12}" "$T/err"
check "live reservation: worktree untouched" [ "$(git -C "$WT" rev-parse HEAD)" = "$wt_before" ]
check "live reservation: step state untouched" [ "$(cat "$FIX/remote-gate/tools-remote-gate/build-dev.rc")" = "$rc_before" ]
check "live reservation: owner kept" grep -qx 'run=other-run' "$OWN"

touch -d '2 hours ago' "$OWN"
gate tester@fakehost tools/remote-gate build-dev
check "stale reservation: taken over, exit 0" [ "$RC" -eq 0 ]
check "reservation released at the end of the run" [ ! -e "$OWN" ]

printf 'run=other-run\nsha=%s\nstarted=0\n' "$CUR" >"$OWN"
gate --resume tester@fakehost tools/remote-gate build-dev
check "live reservation, --resume on the same commit: taken over, exit 0" [ "$RC" -eq 0 ]
check "--resume takeover: released at the end" [ ! -e "$OWN" ]

# ---------------------------------------------------------------------------
# Case 8d (F1, round 3): a runner alive on the host keeps the slug reserved whatever the TTL
# ---------------------------------------------------------------------------
SD=$FIX/remote-gate/tools-remote-gate
start_live() { # $1: seconds the fixture runner lives; the owner file is stale by TTL
   cat >"$SD/live-step.runner" <<EOS
sleep $1
printf 'start=1\nend=2\nhead=%s\n' '$CUR' > '$SD/live-step.meta'
echo 0 > '$SD/live-step.rc'
rm -f '$SD/live-step.pid'
EOS
   rm -f "$SD/live-step.rc" "$SD/live-step.meta"
   bash "$SD/live-step.runner" </dev/null >/dev/null 2>&1 &
   LIVE_PID=$!
   echo "$LIVE_PID" >"$SD/live-step.pid"
   printf 'run=other-run\nsha=%s\nstarted=0\n' "$CUR" >"$OWN"
   touch -d '2 hours ago' "$OWN"
}
echo dirty >>"$WT/a.txt"   # a reset --hard would revert this tracked change
rc_before=$(cat "$SD/build-dev.rc")

start_live 6
gate tester@fakehost tools/remote-gate build-dev
check "live runner, stale owner, no --resume: exit 3" [ "$RC" -eq 3 ]
check "live runner: message names owner run, commit and live step" \
   grep -q "run other-run holds it for ${CUR:0:12} (step live-step still running" "$T/err"
check "live runner: worktree not reset" grep -qx dirty "$WT/a.txt"
check "live runner: worktree HEAD unchanged" [ "$(git -C "$WT" rev-parse HEAD)" = "$CUR" ]
check "live runner: step state untouched" [ "$(cat "$SD/build-dev.rc")" = "$rc_before" ]
check "live runner: owner kept" grep -qx 'run=other-run' "$OWN"
check "live runner: pid file kept, runner alive" kill -0 "$LIVE_PID"

gate --resume tester@fakehost tools/remote-gate live-step
check "live runner, --resume same commit: exit per the step RC (0)" [ "$RC" -eq 0 ]
check "--resume same commit: takeover announced" grep -q "taking over the reservation of run other-run" "$T/err"
check "--resume same commit: worktree kept, no reset" grep -qx dirty "$WT/a.txt"
check "--resume same commit: waited for the live step" grep -q "live-step is still running on tester@fakehost from an earlier run; waiting" "$T/err"
check "--resume same commit: table row" has_row live-step 0 tester@fakehost "${CUR:0:12}"
check "--resume same commit: released at the end" [ ! -e "$OWN" ]
stop_live
git -C "$WT" checkout -q -- a.txt

git -C "$DEV" checkout -q tools/remote-gate
echo d >"$DEV/d.txt"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "feat: d"
C4=$(git -C "$DEV" rev-parse HEAD)
git -C "$DEV" checkout -q main
start_live 30
gate --resume tester@fakehost tools/remote-gate build-dev
check "live runner, --resume on another commit: exit 3" [ "$RC" -eq 3 ]
check "--resume on another commit: message" grep -q "only takes over the same commit" "$T/err"
check "--resume on another commit: worktree not moved" [ "$(git -C "$WT" rev-parse HEAD)" = "$CUR" ]
check "--resume on another commit: owner kept" grep -qx 'run=other-run' "$OWN"
stop_live

# the runner is dead now (its pid file is left behind): stale by TTL, takeover and reset are safe
check "dead pid left behind: pid file still there" [ -f "$SD/live-step.pid" ]
touch -d '2 hours ago' "$OWN"
gate tester@fakehost tools/remote-gate build-dev
check "stale TTL + dead pid: taken over, exit 0" [ "$RC" -eq 0 ]
check "stale TTL + dead pid: worktree reset to the new commit" [ "$(git -C "$WT" rev-parse HEAD)" = "$C4" ]
CUR=$C4

# pid reuse guard: the pid file names a live process that is not our runner
sleep 300 &
SPARE_PID=$!
echo "$SPARE_PID" >"$SD/live-step.pid"
printf 'run=other-run\nsha=%s\nstarted=0\n' "$CUR" >"$OWN"
touch -d '2 hours ago' "$OWN"
gate tester@fakehost tools/remote-gate build-dev
check "pid of another program (reuse guard): not a live runner, taken over, exit 0" [ "$RC" -eq 0 ]
check "pid reuse guard: the other program was not touched" kill -0 "$SPARE_PID"
stop_live
rm -f "$SD/live-step.pid"

# F4: --resume with a step set that omits the live step waits for it first, then lists it
start_live 4
gate --resume tester@fakehost tools/remote-gate after-step
check "resume, live step not requested: exit 0" [ "$RC" -eq 0 ]
check "resume, live step not requested: waited before launching" \
   grep -q "live-step is still running on tester@fakehost from an earlier run; waiting before any step starts" "$T/err"
check "resume, live step not requested: requested step ran after the live one ended (RC 0)" \
   grep -Eq "^after-step +\\| +0 \\|" <<<"$OUT"
check "resume, live step not requested: inherited row with its RC" \
   grep -Eq "^live-step \\(inherited\\) +\\| +0 \\| +1s \\| tester@fakehost +\\| ${CUR:0:12}\$" <<<"$OUT"
check "resume, live step not requested: released at the end" [ ! -e "$OWN" ]
stop_live

# ---------------------------------------------------------------------------
# Case 8g: an incomplete result read on the host never reaches arithmetic. An empty or non-numeric
# start/end gives the duration "-" (the RC is kept); a non-integer RC (empty .rc) is recorded as lost,
# which fails the run. Fixture: a live runner writes the .meta and .rc (%b escapes), inherited by --resume.
# ---------------------------------------------------------------------------
bad_result() { # $1: .meta content, $2: .rc content (printf %b); @CUR@ stands for the commit
   local meta=${1//@CUR@/$CUR}
   rm -f "$SD/live-step.rc" "$SD/live-step.meta"
   cat >"$SD/live-step.runner" <<EOS
sleep 2
printf '%b' '$meta' > '$SD/live-step.meta'
printf '%b' '$2' > '$SD/live-step.rc'
rm -f '$SD/live-step.pid'
EOS
   bash "$SD/live-step.runner" </dev/null >/dev/null 2>&1 &
   LIVE_PID=$!
   echo "$LIVE_PID" >"$SD/live-step.pid"
   printf 'run=other-run\nsha=%s\nstarted=0\n' "$CUR" >"$OWN"
   touch -d '2 hours ago' "$OWN"
   gate --resume tester@fakehost tools/remote-gate after-step
   stop_live
}
# regression: an empty .meta (its fields all missing) with a valid RC: duration "-", the RC kept
bad_result '' '0\n'
check "empty meta: exit 0 (the RC is 0)" [ "$RC" -eq 0 ]
check "empty meta: no crash, the requested step ran" grep -Eq "^after-step +\\| +0 \\|" <<<"$OUT"
check "empty meta: inherited row, duration -" \
   grep -Eq "^live-step \\(inherited\\) +\\| +0 \\| +- +\\| tester@fakehost +\\| \\?\$" <<<"$OUT"
check "empty meta: released at the end" [ ! -e "$OWN" ]
# regression: start/end missing, only the head present: duration "-"
bad_result 'head=@CUR@\n' '0\n'
check "missing start/end: exit 0" [ "$RC" -eq 0 ]
check "missing start/end: duration -" grep -Eq "^live-step \\(inherited\\) +\\| +0 \\| +- +\\|" <<<"$OUT"
# regression: a non-numeric start is a syntax error in $(( )): duration "-", no shell crash
bad_result 'start=1x\nend=2\nhead=@CUR@\n' '0\n'
check "non-numeric start: exit 0, no crash" [ "$RC" -eq 0 ]
check "non-numeric start: duration -" grep -Eq "^live-step \\(inherited\\) +\\| +0 \\| +- +\\|" <<<"$OUT"
# regression: an empty .rc: the step is recorded lost, a failure (exit 1), the complete meta kept
bad_result 'start=1\nend=2\nhead=@CUR@\n' ''
check "empty rc: exit 1 (the inherited step is lost)" [ "$RC" -eq 1 ]
check "empty rc: no crash, lost row, duration from the complete meta" \
   grep -Eq "^live-step \\(inherited\\) +\\| +lost \\| +1s +\\|" <<<"$OUT"
check "empty rc: released at the end" [ ! -e "$OWN" ]

# ---------------------------------------------------------------------------
# Case 8e: the exit trap keeps the reservation while a step runs, releases it otherwise
# ---------------------------------------------------------------------------
rm -f "$SSH_SHIM_FAIL"
REMOTE_GATE_MAX_POLL_FAILS=3 gate tester@fakehost tools/remote-gate hold-step
rm -f "$SSH_SHIM_FAIL"
check "trap, step alive: polling gave up, exit 3" [ "$RC" -eq 3 ]
check "trap, step alive: reservation kept" grep -qx 'run=.*' "$OWN"
check "trap, step alive: kept message" grep -q "reservation of tools-remote-gate kept: step hold-step is still running" "$T/err"
check "trap, step alive: resume command printed" \
   grep -qF "tools/remote_gate.sh --resume tester@fakehost tools/remote-gate hold-step" "$T/err"
check "trap, step alive: step not killed" [ -f "$SD/hold-step.pid" ]
gate tester@fakehost tools/remote-gate hold-step
check "trap, step alive: a new run without --resume is refused (exit 3)" [ "$RC" -eq 3 ]
check "trap, step alive: refusal names the live step" grep -q "step hold-step still running" "$T/err"
gate --resume tester@fakehost tools/remote-gate hold-step
check "trap, step alive: --resume picks the result up, exit 0" [ "$RC" -eq 0 ]
check "trap, step alive: released after the resume" [ ! -e "$OWN" ]

REMOTE_GATE_MAX_POLL_FAILS=3 gate tester@fakehost tools/remote-gate flash-step
rm -f "$SSH_SHIM_FAIL"
check "trap, no step alive: polling gave up, exit 3" [ "$RC" -eq 3 ]
check "trap, no step alive: reservation released" [ ! -e "$OWN" ]
no_resume_hint() { ! grep -q "pick the results up with" "$T/err"; }
check "trap, no step alive: no resume hint" no_resume_hint

# ---------------------------------------------------------------------------
# Case 8f (F5): controller fence. swap-step hands the token to another run (a takeover); the
# superseded controller launches nothing more and never touches .owner (heartbeat, release).
# ---------------------------------------------------------------------------
rm -f "$SD/ok-step.pid" "$SD/ok-step.runner" "$SD/ok-step.rc"
gate tester@fakehost tools/remote-gate swap-step ok-step
check "superseded controller: exit 3" [ "$RC" -eq 3 ]
check "superseded controller: message" \
   grep -qF "remote-gate: controller superseded by run intruder-run — not launching ok-step" "$T/err"
check "superseded controller: no ok-step pid" [ ! -e "$SD/ok-step.pid" ]
check "superseded controller: no ok-step runner" [ ! -e "$SD/ok-step.runner" ]
check "superseded controller: no ok-step rc" [ ! -e "$SD/ok-step.rc" ]
check "superseded controller: release left the token" grep -qx 'run=intruder-run' "$OWN"
owner_not_touched() { [ -n "$(find "$OWN" -mmin +60)" ]; }
check "superseded controller: heartbeat left .owner unchanged (mtime)" owner_not_touched
rm -f "$OWN"

# a launch waits for the slug lock at most REMOTE_GATE_LOCK_WAIT s; the release then keeps .owner
rm -f "$FIX/grabbed" "$SD/ok-step.pid" "$SD/ok-step.runner"
REMOTE_GATE_LOCK_WAIT=1 gate tester@fakehost tools/remote-gate grab-step ok-step
check "slug lock busy at launch: exit 3" [ "$RC" -eq 3 ]
check "slug lock busy at launch: message" \
   grep -qF "remote-gate: slug tools-remote-gate busy: ~/remote-gate/tools-remote-gate/.lock held for 1s on tester@fakehost — not launching ok-step" "$T/err"
check "slug lock busy at launch: no ok-step pid" [ ! -e "$SD/ok-step.pid" ]
check "slug lock busy at launch: no ok-step runner" [ ! -e "$SD/ok-step.runner" ]
check "slug lock busy at release: warning" \
   grep -qF "remote-gate: warning: reservation of tools-remote-gate not released: ~/remote-gate/tools-remote-gate/.lock held for 1s" "$T/err"
check "slug lock busy at release: owner kept" grep -qx 'run=.*' "$OWN"
flock "$SD/.lock" true   # waits for the fixture lock holder to end
rm -f "$OWN" "$FIX/grabbed"

# the preparation (reservation decision, reset, token switch) waits for the slug lock too
wt_before=$(git -C "$WT" rev-parse HEAD)
flock "$SD/.lock" sleep 4 &
SPARE_PID=$!
sleep 0.5
REMOTE_GATE_LOCK_WAIT=1 gate tester@fakehost tools/remote-gate build-dev
check "slug lock busy at preparation: exit 3" [ "$RC" -eq 3 ]
check "slug lock busy at preparation: message" \
   grep -qF "remote-gate: slug tools-remote-gate busy: $SD/.lock held for 1s" "$T/err"
check "slug lock busy at preparation: no owner written" [ ! -e "$OWN" ]
check "slug lock busy at preparation: worktree untouched" [ "$(git -C "$WT" rev-parse HEAD)" = "$wt_before" ]
wait "$SPARE_PID" || true
SPARE_PID=""

# --resume: the live-step snapshot is taken under the slug lock (the ssh shim has a fixture
# process hold it just before the snapshot script runs)
rm -f "$SD/ok-step.pid" "$SD/ok-step.runner" "$SSH_SHIM_GRAB.held"
# shellcheck disable=SC2016
printf '%s\n' 'echo "remote-gate: slug lock $D/.lock busy' >"$SSH_SHIM_GRAB"
REMOTE_GATE_LOCK_WAIT=1 gate --resume tester@fakehost tools/remote-gate ok-step
rm -f "$SSH_SHIM_GRAB"
check "slug lock busy at the live-step snapshot: exit 3" [ "$RC" -eq 3 ]
check "slug lock busy at the live-step snapshot: host message" \
   grep -qF "remote-gate: slug lock $SD/.lock busy for 1s" "$T/err"
check "slug lock busy at the live-step snapshot: message" \
   grep -qF "remote-gate: could not list the live steps of tools-remote-gate on tester@fakehost (ssh failure or slug lock busy, see above)" "$T/err"
check "slug lock busy at the live-step snapshot: nothing launched" [ ! -e "$SD/ok-step.pid" ]
flock "$SD/.lock" true   # waits for the fixture lock holder to end
rm -f "$OWN" "$SSH_SHIM_GRAB.held"

# ---------------------------------------------------------------------------
# Case 8c (F2): the shared-clone lock serialises preparations; two slugs both prepare
# ---------------------------------------------------------------------------
set +e
(cd "$DEV" && REMOTE_GATE_LOCK_WAIT=1 flock "$REMOTE_GATE_SHARED_LOCK" -c "bash '$SCRIPT' tester@fakehost tools/remote-gate build-dev") \
   >"$T/out" 2>"$T/err"
RC=$?
set -e
check "shared lock held by another run: exit 3" [ "$RC" -eq 3 ]
check "shared lock held by another run: message" grep -q "shared clone busy" "$T/err"
check "shared lock held: first slug untouched" [ "$(git -C "$WT" rev-parse HEAD)" = "$CUR" ]

gate tester@fakehost probe build-dev
check "second slug (probe) prepared under the same lock: exit 0" [ "$RC" -eq 0 ]
check "second slug: worktree at its commit" \
   [ "$(git -C "$FIX/workspaces/aclida-probe" rev-parse HEAD)" = "$(git -C "$DEV" rev-parse probe)" ]
gate tester@fakehost tools/remote-gate build-dev
check "first slug still prepares after the second: exit 0" [ "$RC" -eq 0 ]

# ---------------------------------------------------------------------------
# Case 9: shared clone on a detached HEAD, main cannot fast-forward: exit 3
# ---------------------------------------------------------------------------
git -C "$SHARED" checkout -q --detach
unrelated=$(git -C "$SHARED" commit-tree "$(git -C "$SHARED" rev-parse 'HEAD^{tree}')" -m unrelated)
git -C "$SHARED" update-ref refs/heads/main "$unrelated"
gate tester@fakehost tools/remote-gate build-dev
check "ff impossible: exit 3" [ "$RC" -eq 3 ]
check "ff impossible: message" grep -q "cannot fast-forward main" "$T/err"

# ---------------------------------------------------------------------------
# Case 9b (2a): the flow step keeps its log in the state dir, fails on a dependency line, and
# otherwise leaves the baseline comparison to decide; every step runs without COLORFGBG
# ---------------------------------------------------------------------------
# Case 9 above made the shared clone's main unrelated to the bare repo: put it back first
git -C "$SHARED" update-ref refs/heads/main "$(git -C "$BARE" rev-parse refs/heads/main)"
git -C "$DEV" checkout -q -b flow-gate main
mkdir -p "$DEV/tools/ci"
cp "$HERE/ci/run_prove_flow.sh" "$DEV/tools/ci/run_prove_flow.sh"
cat >"$DEV/tools/prove.sh" <<'EOF'
#!/usr/bin/env bash
# fixture stand-in for tools/prove.sh: prints $FAKE_PROVE_OUT and exits $FAKE_PROVE_RC
cat "${FAKE_PROVE_OUT:-/dev/null}"
exit "${FAKE_PROVE_RC:-0}"
EOF
cat >"$DEV/tools/ci/check_prove_flow.sh" <<'EOF'
#!/usr/bin/env bash
# fixture stand-in for the baseline comparison: records its arguments, exits $FAKE_CHECK_RC
echo "check $*" >>"$FIXTURE_HOME/check.txt"
exit "${FAKE_CHECK_RC:-0}"
EOF
chmod +x "$DEV/tools/prove.sh" "$DEV/tools/ci/run_prove_flow.sh" "$DEV/tools/ci/check_prove_flow.sh"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "chore: fixture flow stubs"
git -C "$DEV" checkout -q main
FGSHA=$(git -C "$DEV" rev-parse flow-gate)
FG=$FIX/remote-gate/flow-gate
WTF=$FIX/workspaces/aclida-flow-gate
printf 'unproved check\nprove.sh: dependency common of cli failed\n' >"$T/prove-dep.out"
printf 'unproved check\n' >"$T/prove-other.out"

: >"$FIX/check.txt"
FAKE_PROVE_OUT=$T/prove-dep.out FAKE_PROVE_RC=1 gate tester@fakehost flow-gate flow
check "2a: dependency line: flow step RC 1" has_row flow 1 tester@fakehost "${FGSHA:0:12}"
check "2a: dependency line: exit 1" [ "$RC" -eq 1 ]
check "2a: dependency line: named in the step log" grep -q "a dependency of libs/cli is red" "$FG/flow.log"
check "2a: dependency line: comparison not run" [ ! -s "$FIX/check.txt" ]
check "2a: flow log lives in the state dir" [ -s "$FG/prove-flow.txt" ]
check "2a: no prove-flow.txt left in the worktree" [ ! -e "$WTF/prove-flow.txt" ]
check "2a: no untracked file in the worktree outside the seeded cache" \
   [ -z "$(git -C "$WTF" status --porcelain | grep -v '^?? \.proof-cache/' || true)" ]

: >"$FIX/check.txt"
FAKE_PROVE_OUT=$T/prove-other.out FAKE_PROVE_RC=1 FAKE_CHECK_RC=0 gate tester@fakehost flow-gate flow
check "2a: red without dependency line, within baseline: RC 0" [ "$RC" -eq 0 ]
check "2a: the baseline comparison runs on the state-dir log" \
   grep -qF "check $FG/prove-flow.txt tools/proof_baseline/cli.txt cli" "$FIX/check.txt"

: >"$FIX/check.txt"
FAKE_PROVE_OUT=$T/prove-other.out FAKE_PROVE_RC=1 FAKE_CHECK_RC=1 gate tester@fakehost flow-gate flow
check "2a: red beyond the baseline: flow RC 1" has_row flow 1 tester@fakehost "${FGSHA:0:12}"

: >"$FIX/check.txt"
FAKE_PROVE_OUT=$T/prove-other.out FAKE_PROVE_RC=0 gate tester@fakehost flow-gate flow
check "2a: green prove.sh: flow RC 0" [ "$RC" -eq 0 ]
check "2a: green prove.sh: comparison not run" [ ! -s "$FIX/check.txt" ]

# 2c: the per-crate prove-diff rows report their own RC (the fixture table fails prove-diff-cli)
gate tester@fakehost flow-gate prove-diff-cli prove-diff-common
check "2c: per-crate failure: its row RC 1" has_row prove-diff-cli 1 tester@fakehost "${FGSHA:0:12}"
check "2c: per-crate failure: the other crate row RC 0" has_row prove-diff-common 0 tester@fakehost "${FGSHA:0:12}"
check "2c: per-crate failure: exit 1" [ "$RC" -eq 1 ]

# The environment of a step: COLORFGBG removed, the state dir exported
gate tester@fakehost flow-gate env-step
check "env: COLORFGBG absent, REMOTE_GATE_STATE set, REMOTE_GATE_SLUG the state dir name" \
   [ "$(cat "$FIX/env.txt")" = "unset|$FG|${FG##*/}" ]

# ---------------------------------------------------------------------------
# Case 10: the closing preset expands to the full closing line, in order, and only alone
# ---------------------------------------------------------------------------
CLOSING_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run tester@fakehost tools/remote-gate closing)
ORDER=$(sed -n 's/^  \([a-z0-9-]*\) *heavy=.*/\1/p' <<<"$CLOSING_PLAN" | tr '\n' ' ')
check "closing expands to the closing line, in order (2c rows included)" \
   [ "$ORDER" = "build-dev build-style-dev build-style-release build-release build-all-crates test-cli test check-client probe-help-surface probe-framework-only probe-execution-context e2e prove prove-diff-common prove-diff-style prove-diff-reflow prove-diff-layout prove-diff-aclida-terminal prove-diff-cli prove-diff-docgen flow coverage reqs pot dco pre-review " ]
FAST_PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run tester@fakehost tools/remote-gate fast)
FAST_ORDER=$(sed -n 's/^  \([a-z0-9-]*\) *heavy=.*/\1/p' <<<"$FAST_PLAN" | tr '\n' ' ')
check "fast expands to ci-local-fast then coverage, in order" \
   [ "$FAST_ORDER" = "ci-local-fast coverage " ]
check "closing: probe rows run the CI scripts, heavy" \
   grep -Eq 'probe-execution-context +heavy=yes libs/cli/tests/scripts/check_execution_context.sh$' <<<"$CLOSING_PLAN"
REAL_HELP=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --help 2>&1)
check "help (real table): lists the fast preset" \
   grep -q "^  fast  ci-local-fast coverage" <<<"$REAL_HELP"
check "help (real table): lists the test step" \
   grep -Eq "^  test +heavy=yes gmake test$" <<<"$REAL_HELP"
check "help (real table): lists a probe step, heavy" \
   grep -Eq "^  probe-execution-context +heavy=yes" <<<"$REAL_HELP"
check "closing: check-client runs gmake check-client, heavy" \
   grep -Eq 'check-client +heavy=yes gmake check-client$' <<<"$CLOSING_PLAN"
check "closing: style builds run alr build and alr build --release" \
   grep -Eq 'build-style-dev +heavy=yes cd libs/style && alr build$' <<<"$CLOSING_PLAN"
check "closing: style release build" \
   grep -Eq 'build-style-release +heavy=yes cd libs/style && alr build --release$' <<<"$CLOSING_PLAN"
check "closing: build-all-crates runs the script, heavy" \
   grep -Eq 'build-all-crates +heavy=yes tools/ci/build_all_crates.sh$' <<<"$CLOSING_PLAN"
check "closing: prove-diff runs one row per crate" \
   grep -Eq 'prove-diff-aclida-terminal +heavy=no +tools/prove_diff.sh aclida_terminal$' <<<"$CLOSING_PLAN"
# shellcheck disable=SC2016 # the regex is single-quoted on purpose: "$REMOTE_GATE_STATE" is literal text
check "closing: flow runs the CI flow gate with its log in the state dir" \
   grep -Eq 'flow +heavy=yes tools/ci/run_prove_flow.sh "\$REMOTE_GATE_STATE/prove-flow.txt"$' <<<"$CLOSING_PLAN"
check "closing: coverage runs coverage-test, coverage-report-xml, check-coverage" \
   grep -Eq 'coverage +heavy=yes gmake coverage-test coverage-report-xml check-coverage$' <<<"$CLOSING_PLAN"
check "closing: reqs runs validate-reqs and trace-check" \
   grep -Eq 'reqs +heavy=yes gmake validate-reqs trace-check$' <<<"$CLOSING_PLAN"
check "closing: pre-review runs with BASE=main" \
   grep -Eq 'pre-review +heavy=yes gmake pre-review BASE=main$' <<<"$CLOSING_PLAN"
gate tester@fakehost tools/remote-gate closing build-dev
check "closing with another step: exit 2" [ "$RC" -eq 2 ]
check "closing with another step: message" grep -q "is a preset: give it alone" "$T/err"

# ---------------------------------------------------------------------------
# Cold proof (T-a, T-b, T-e): the prove step runs tools/prove_cold.sh, which archives the caches
# by mv and proves cold; a resumed prove archives nothing; a seed is not copied into a prove slug.
# The branch carries the real wrapper and prove_lib.sh, and a fake tools/prove.sh (cold checks).
# ---------------------------------------------------------------------------
echo "prove|yes||tools/prove_cold.sh -- -k" >>"$T/steps.table"
git -C "$DEV" checkout -q -b tools/cold-prove main
mkdir -p "$DEV/tools"
cp "$HERE/prove_cold.sh" "$HERE/prove_lib.sh" "$DEV/tools/"
cat >"$DEV/tools/prove.sh" <<'EOF'
#!/usr/bin/env bash
# fake prover (self-test fixture): cold-start checks, launch log, fresh capture
set -u
count=$(( $(cat "$FIXTURE_HOME/cold-count.txt" 2>/dev/null || echo 0) + 1 ))
echo "$count" >"$FIXTURE_HOME/cold-count.txt"
root=${PROOF_CACHE_DIR:-.proof-cache}
bad=""
[ "${PROOF_CACHE:-}" = off ] || bad="$bad cache-on"
[ -d "$root" ] || bad="$bad no-cache-root"
[ ! -e "$root/sentinel" ] || bad="$bad cache-sentinel"
for c in common style reflow layout aclida_terminal cli docgen; do
   [ ! -e "libs/$c/obj/gnatprove" ] || bad="$bad obj-$c"
done
echo "launch $count bad=${bad:-none}" >>"$FIXTURE_HOME/cold-launch.txt"
[ -z "$bad" ] || exit 4
mkdir -p "$root/fake-token/cli"
echo "capture $count" >"$root/fake-token/cli/last-run.txt"
EOF
chmod +x "$DEV/tools/prove_cold.sh" "$DEV/tools/prove.sh"
git -C "$DEV" add -A
git -C "$DEV" commit -q -m "test: cold prove fixture"
C4=$(git -C "$DEV" rev-parse HEAD)
git -C "$DEV" checkout -q main
COLD_WT=$FIX/workspaces/aclida-tools-cold-prove
COLD_STATE=$FIX/remote-gate/tools-cold-prove
cold_archives() { find "$COLD_STATE/proof-archive" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | wc -l; }
cold_newest() { find "$COLD_STATE/proof-archive" -mindepth 1 -maxdepth 1 -type d | sort | tail -1; }

# Case P1 (T-e, first launch): the slug worktree is not seeded from the shared clone, so the archive
# of this launch lists no move; the prover starts cold.
gate tester@fakehost tools/cold-prove prove
check "P1 cold prove: exit 0" [ "$RC" -eq 0 ]
check "P1 cold prove: table row" has_row prove 0 tester@fakehost "${C4:0:12}"
check "P1 cold prove: prover launched once, cold" \
   [ "$(cat "$FIX/cold-launch.txt" 2>/dev/null | grep -c ' bad=none$')" -eq 1 ]
check "P1 cold prove: one archive" [ "$(cold_archives)" -eq 1 ]
check "P1 cold prove: no seed archived (nothing moved)" [ ! -s "$(cold_newest)/moves.txt" ]
check "P1 cold prove: seed not copied into the worktree" [ ! -e "$COLD_WT/.proof-cache/vc" ]

# Case P2 (T-a): stale results in the shared clone, the slug cache and the 7 result trees; a plain
# re-run of the same commit (no --resume) archives all of them by mv and proves cold.
echo stale >"$COLD_WT/.proof-cache/sentinel"
for c in common style reflow layout aclida_terminal cli docgen; do
   mkdir -p "$COLD_WT/libs/$c/obj/gnatprove"
   echo stale >"$COLD_WT/libs/$c/obj/gnatprove/sentinel"
done
gate tester@fakehost tools/cold-prove prove
check "T-a cold re-run: exit 0" [ "$RC" -eq 0 ]
check "T-a cold re-run: prover saw no stale tree (bad=none)" \
   [ "$(grep -c ' bad=none$' "$FIX/cold-launch.txt")" -eq 2 ]
check "T-a cold re-run: second archive" [ "$(cold_archives)" -eq 2 ]
NEW_ARCHIVE=$(cold_newest)
check "T-a cold re-run: slug cache sentinel archived" [ -f "$NEW_ARCHIVE/01-.proof-cache/sentinel" ]
check "T-a cold re-run: cli result sentinel archived" [ -f "$NEW_ARCHIVE/07-libs_cli_obj_gnatprove/sentinel" ]
check "T-a cold re-run: 8 moves listed" [ "$(wc -l <"$NEW_ARCHIVE/moves.txt")" -eq 8 ]
check "T-a cold re-run: shared clone untouched" [ -f "$SHARED/.proof-cache/vc" ]
check "T-a cold re-run: new capture published" grep -qx 'capture 2' "$COLD_WT/.proof-cache/fake-token/cli/last-run.txt"

# Case P3 (T-b): --resume on the same commit reuses the finished prove: no launch, no archive, no
# retention. Two old archives are seeded first, so a retention that wrongly ran would have something
# to trash; a fake trash first on the host PATH logs its calls (the real trash is never reached).
mkdir -p "$COLD_STATE/proof-archive/20200101T000000Z" "$COLD_STATE/proof-archive/20200102T000000Z"
mkdir -p "$T/trashfake"
cat >"$T/trashfake/trash" <<'EOF'
#!/usr/bin/env bash
# fake trash (self-test fixture): records the path it was asked to trash, moves nothing
printf '%s\n' "$1" >>"$FIXTURE_HOME/trash-calls.txt"
EOF
chmod +x "$T/trashfake/trash"
: >"$FIX/trash-calls.txt"
PATH="$T/trashfake:$PATH" gate --resume tester@fakehost tools/cold-prove prove
check "T-b resume: exit 0" [ "$RC" -eq 0 ]
check "T-b resume: reuse reported" grep -q "reused prove" "$T/err"
check "T-b resume: prover not relaunched (still 2 launches)" [ "$(cat "$FIX/cold-count.txt")" -eq 2 ]
check "T-b resume: no new archive (the two seeds and the two earlier ones)" [ "$(cold_archives)" -eq 4 ]
check "T-b resume: no retention ran (no trash call)" [ ! -s "$FIX/trash-calls.txt" ]
check "T-b resume: seeded old archives still there" [ -d "$COLD_STATE/proof-archive/20200101T000000Z" ]

# Case P4: the dry-run plan states the seed rule of the requested steps (no ssh, nothing pushed)
gate --dry-run tester@fakehost tools/cold-prove prove
check "P4 dry-run: plan says no seed when prove is requested" grep -q "no .proof-cache seed" <<<"$OUT"
gate --dry-run tester@fakehost tools/cold-prove build-dev
check "P4 dry-run: plan says the seed is used without prove" grep -q "seeded when absent" <<<"$OUT"

# ---------------------------------------------------------------------------
# Static checks: the step table documents every allowlisted step, and the flow step has no
# `|| true` (its RC is decided by run_prove_flow.sh, never swallowed)
# ---------------------------------------------------------------------------
STEPS=$(env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --help | sed -n 's/^  \([a-z0-9-]*\) *heavy=.*/\1/p')
check "help lists the allowlist" [ -n "$STEPS" ]
for step in $STEPS; do
   check "step table documents step $step" grep -Eq "^$step\|" "$HERE/gate_steps.txt"
done
check "flow step: no '|| true' in the table" \
   [ -z "$(grep '^flow|' "$HERE/gate_steps.txt" | grep -F '|| true' || true)" ]
check "header points at the shared step table" grep -Fq "tools/gate_steps.txt" "$SCRIPT"

# ---------------------------------------------------------------------------
# Waiver argument (PRE_REVIEW_ALLOW) on the fake host: forwarded, not inherited, validated, and a
# --resume reuses a result only for the same command
# ---------------------------------------------------------------------------
RG_DIR=$FIX/remote-gate/tools-remote-gate
rm -f "$RG_DIR/argruns.txt"
export PRE_REVIEW_ALLOW=ENVONLY_NOT_FORWARDED
gate tester@fakehost tools/remote-gate argstep:BASE=main:PRE_REVIEW_ALLOW=MASKING,SPARK_X
unset PRE_REVIEW_ALLOW
check "waiver remote: exit 0" [ "$RC" -eq 0 ]
check "waiver remote: step receives the list (space-separated)" \
   grep -qF "args=BASE=main PRE_REVIEW_ALLOW=MASKING SPARK_X" "$RG_DIR/argstep.log"
check "waiver remote: the exported environment is not forwarded" \
   grep -qF "env=unset args=BASE=main" "$RG_DIR/argstep.log"
check "waiver remote: waiver line in the table" \
   grep -qF "waiver: argstep BASE=main PRE_REVIEW_ALLOW='MASKING SPARK_X' (human decision" <<<"$OUT"
# The waiver is readable in clear in the host state files (the runner and the meta), not only as base64
check "waiver remote: the runner shows the command in clear" \
   grep -qF "# command=" "$RG_DIR/argstep.runner"
check "waiver remote: the runner shows the waiver in clear" \
   grep -qF "PRE_REVIEW_ALLOW='MASKING SPARK_X'" "$RG_DIR/argstep.runner"
check "waiver remote: the meta shows the waiver in clear (command=)" \
   grep -q "^command=.*PRE_REVIEW_ALLOW='MASKING SPARK_X'$" "$RG_DIR/argstep.meta"
check "waiver remote: the meta keeps command_b64 (used by --resume)" grep -q "^command_b64=" "$RG_DIR/argstep.meta"

export PRE_REVIEW_ALLOW=EXPORTED_ONLY
gate tester@fakehost tools/remote-gate argstep
unset PRE_REVIEW_ALLOW
check "remote env only: exit 0" [ "$RC" -eq 0 ]
check "remote env only: exported PRE_REVIEW_ALLOW is NOT received" grep -qx "env=unset args=" "$RG_DIR/argstep.log"

gate tester@fakehost tools/remote-gate 'argstep:PRE_REVIEW_ALLOW=masking;rm'
check "remote invalid waiver: exit 2" [ "$RC" -eq 2 ]
check "remote invalid waiver: message" grep -q "invalid PRE_REVIEW_ALLOW 'masking;rm'" "$T/err"
gate tester@fakehost tools/remote-gate argstep:FOO=1
check "remote unknown argument: exit 2" [ "$RC" -eq 2 ]

rm -f "$RG_DIR/argruns.txt"
gate tester@fakehost tools/remote-gate argstep:BASE=main
check "resume setup: argstep ran once" [ "$(wc -l <"$RG_DIR/argruns.txt")" -eq 1 ]
gate --resume tester@fakehost tools/remote-gate argstep:BASE=main:PRE_REVIEW_ALLOW=MASKING
check "resume with a waiver: the result without it is not reused" [ "$(wc -l <"$RG_DIR/argruns.txt")" -eq 2 ]
gate --resume tester@fakehost tools/remote-gate argstep:BASE=main:PRE_REVIEW_ALLOW=MASKING
check "resume with the same command: reused" [ "$(wc -l <"$RG_DIR/argruns.txt")" -eq 2 ]
check "resume with the same command: reuse reported" grep -q "reused argstep" "$T/err"

# ---------------------------------------------------------------------------
# Case D: --detach. Invalid arguments are refused here (exit 2, no ssh, no run state).
# A valid one returns at once, and its pilot runs the gate to the same table as the foreground mode.
# ---------------------------------------------------------------------------
export ACLIDA_GATE_RUNS=$T/detach-runs
DETACH_CALLS=$(ssh_calls)
gate --detach tester@fakehost tools/remote-gate nosuchstep
check "detach unknown step: exit 2" [ "$RC" -eq 2 ]
check "detach unknown step: message" grep -q "unknown step 'nosuchstep'" "$T/err"
gate --detach tester@fakehost no-such-ref build-dev
check "detach unknown ref: exit 2" [ "$RC" -eq 2 ]
check "detach unknown ref: message" grep -q "neither a local branch nor a commit" "$T/err"
gate --detach --dry-run tester@fakehost tools/remote-gate build-dev
check "detach with dry run: exit 2" [ "$RC" -eq 2 ]
check "detach with dry run: message" grep -q "cannot be combined with --dry-run" "$T/err"
check "detach invalid: no ssh call" [ "$(ssh_calls)" -eq "$DETACH_CALLS" ]
check "detach invalid: no run state" [ ! -e "$ACLIDA_GATE_RUNS" ]

# shellcheck disable=SC2016 # the table line is written verbatim: $FIXTURE_HOME expands when the step runs
printf 'slow-detach|no||echo run >> "$FIXTURE_HOME/slow-count.txt"; sleep 3\n' >>"$T/steps.table"
: >>"$FIX/count.txt"
: >>"$FIX/slow-count.txt"
COUNT_BEFORE=$(wc -l <"$FIX/count.txt")
SLOW_BEFORE=$(wc -l <"$FIX/slow-count.txt")
START=$SECONDS
set +e
LAUNCH=$(cd "$DEV" && bash "$SCRIPT" --detach tester@fakehost tools/remote-gate slow-detach count-step 2>"$T/err")
LRC=$?
set -e
ELAPSED=$((SECONDS - START))
RUN_D=${LAUNCH%%$'\n'*}
RUN_D=${RUN_D#state=accepted run=}
check "detach valid: exit 0" [ "$LRC" -eq 0 ]
check "detach valid: returns in under 5 s while the host prepares and the step sleeps" [ "$ELAPSED" -lt 5 ]
check "detach valid: first line is state=accepted run=<32 hex>" \
   grep -Eqx 'state=accepted run=[0-9a-f]{32}' <<<"$LAUNCH"
set +e
WAIT=$(cd "$DEV" && python3 "$HERE/gate_detach.py" wait "$RUN_D" --seconds 90 2>"$T/wait.err")
WRC=$?
set -e
check "detach valid: wait ends with exit 0" [ "$WRC" -eq 0 ]
check "detach valid: state line ok gate_rc=0" [ "$(tail -1 <<<"$WAIT")" = "state=ok run=$RUN_D gate_rc=0" ]
C_D=$(git -C "$DEV" rev-parse tools/remote-gate)
OUT=$WAIT
check "detach valid: table row slow-detach" has_row slow-detach 0 tester@fakehost "${C_D:0:12}"
check "detach valid: table row count-step" has_row count-step 0 tester@fakehost "${C_D:0:12}"
check "detach valid: step slow-detach ran once" [ "$(wc -l <"$FIX/slow-count.txt")" -eq $((SLOW_BEFORE + 1)) ]
check "detach valid: step count-step ran once" [ "$(wc -l <"$FIX/count.txt")" -eq $((COUNT_BEFORE + 1)) ]
check "detach valid: worktree at the commit" \
   [ "$(git -C "$FIX/workspaces/aclida-tools-remote-gate" rev-parse HEAD)" = "$C_D" ]

# The ref moved between the launch and the pilot: the pilot refuses before any push (exit 3 -> gate_rc=3)
BOGUS=0000000000000000000000000000000000000000
MOVED_CALLS=$(ssh_calls)
set +e
LAUNCH_M=$(cd "$DEV" && python3 "$HERE/gate_detach.py" launch --kind remote --script "$SCRIPT" --cwd "$DEV" \
   --sha "$BOGUS" -- tester@fakehost tools/remote-gate ok-step 2>/dev/null)
set -e
RUN_M=${LAUNCH_M%%$'\n'*}
RUN_M=${RUN_M#state=accepted run=}
set +e
WAIT_M=$(cd "$DEV" && python3 "$HERE/gate_detach.py" wait "$RUN_M" --seconds 90 2>"$T/wait.err")
WRC=$?
set -e
check "ref moved: wait exit 1 (failed)" [ "$WRC" -eq 1 ]
check "ref moved: state line gate_rc=3" [ "$(tail -1 <<<"$WAIT_M")" = "state=failed run=$RUN_M gate_rc=3" ]
check "ref moved: message names the moved ref" \
   grep -q "ref 'tools/remote-gate' moved since the detached launch" <<<"$WAIT_M"
check "ref moved: no ssh call, nothing pushed" [ "$(ssh_calls)" -eq "$MOVED_CALLS" ]

# ---------------------------------------------------------------------------
# Case M: the make wrapper. make -n prints the command without running it: DETACH=1 adds --detach,
# the default command line is unchanged, any other DETACH value is a usage error.
# ---------------------------------------------------------------------------
ROOT=$(cd "$HERE/.." && pwd)
MAKE_PLAIN=$(make -n -C "$ROOT" remote-gate REMOTE_ARGS="tester@fakehost tools/remote-gate build-dev" 2>&1)
check "make remote-gate: default command line unchanged" \
   grep -qxF "bash tools/remote_gate.sh tester@fakehost tools/remote-gate build-dev" <<<"$MAKE_PLAIN"
MAKE_DETACH=$(make -n -C "$ROOT" remote-gate DETACH=1 REMOTE_ARGS="tester@fakehost tools/remote-gate build-dev" 2>&1)
check "make remote-gate DETACH=1: command passes --detach" \
   grep -qxF "bash tools/remote_gate.sh --detach tester@fakehost tools/remote-gate build-dev" <<<"$MAKE_DETACH"
set +e
MAKE_BAD=$(make -s -C "$ROOT" remote-gate DETACH=2 REMOTE_ARGS="tester@fakehost tools/remote-gate build-dev" 2>&1)
MAKE_BAD_RC=$?
set -e
check "make remote-gate DETACH=2: exit 2" [ "$MAKE_BAD_RC" -eq 2 ]
check "make remote-gate DETACH=2: message" grep -q "DETACH must be 1 or empty, got '2'" <<<"$MAKE_BAD"
# A real run of the default make path (no DETACH on the command line): --help runs no step and no ssh
MAKE_HELP_RC=0
MAKE_HELP=$(make -s -C "$ROOT" remote-gate REMOTE_ARGS="--help" 2>&1) || MAKE_HELP_RC=$?
check "make remote-gate without DETACH: the guard lets the default run through" [ "$MAKE_HELP_RC" -eq 0 ]
check "make remote-gate without DETACH: remote_gate.sh help printed" \
   grep -q "^usage: tools/remote_gate.sh" <<<"$MAKE_HELP"

# ---------------------------------------------------------------------------
# Case E: the expected commit is the pilot's internal --expect-sha option. No environment variable is read:
# an exported REMOTE_GATE_EXPECT_SHA leaves the default mode unchanged.
# ---------------------------------------------------------------------------
export REMOTE_GATE_EXPECT_SHA=0000000000000000000000000000000000000000
gate --dry-run tester@fakehost tools/remote-gate build-dev
check "exported expect sha, dry run: exit 0 as without it" [ "$RC" -eq 0 ]
gate tester@fakehost tools/remote-gate build-dev
check "exported expect sha, real run: exit 0 as without it" [ "$RC" -eq 0 ]
check "exported expect sha, real run: no moved message" [ -z "$(grep moved "$T/err" || true)" ]
unset REMOTE_GATE_EXPECT_SHA

ZERO_SHA=0000000000000000000000000000000000000000
E_CALLS=$(ssh_calls)
gate --expect-sha "$ZERO_SHA" tester@fakehost tools/remote-gate ok-step
check "expect-sha wrong: exit 3" [ "$RC" -eq 3 ]
check "expect-sha wrong: message" grep -q "moved since the detached launch" "$T/err"
check "expect-sha wrong: no ssh call, nothing pushed" [ "$(ssh_calls)" -eq "$E_CALLS" ]
gate --expect-sha abc tester@fakehost tools/remote-gate ok-step
check "expect-sha malformed: exit 2" [ "$RC" -eq 2 ]
check "expect-sha malformed: message" grep -q "must be a full commit id" "$T/err"
gate --detach --expect-sha "$ZERO_SHA" tester@fakehost tools/remote-gate ok-step
check "expect-sha with detach: exit 2" [ "$RC" -eq 2 ]
check "expect-sha with detach: message" grep -q "internal to the detached pilot" "$T/err"
gate --dry-run --expect-sha "$ZERO_SHA" tester@fakehost tools/remote-gate ok-step
check "expect-sha with dry run: exit 2" [ "$RC" -eq 2 ]
check "expect-sha refusals: no ssh call" [ "$(ssh_calls)" -eq "$E_CALLS" ]

PLAN=$(cd "$DEV" && env -u REMOTE_GATE_STEP_TABLE bash "$SCRIPT" --dry-run tester@fakehost tools/remote-gate \
   pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING)
check "waiver dry run (real table): planned command" \
   grep -q "gmake pre-review BASE=main PRE_REVIEW_ALLOW=MASKING" <<<"$PLAN"

echo "1..$CASES"
if [ "$FAILS" -gt 0 ]; then
   echo "remote-gate self-test: $FAILS of $CASES check(s) failed" >&2
   exit 1
fi
echo "remote-gate self-test: all $CASES checks passed"
