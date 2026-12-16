# Runner packet

A **runner** is a cheap agent that launches one gate (remote or local), waits for it, and reports the exit
codes. It edits no source. The orchestrator fills the `<…>` fields of the packet below and sends it as the
runner's prompt; the runner starts with a fresh context, so the packet must be self-contained. Heavy gate
steps of a task oracle (`build`, `test`, `e2e`, `prove`, `coverage`) and the `closing` preset go through this
packet; see [`README.md`](README.md) and `.claude/commands/dev.md` (`/dev` step 5).

---

## GOAL

Run `<steps | closing>` on `<user@host | local>` for branch `<BRANCH>`. Report, for each step, its RC, its
duration, the host and the tested HEAD. Expected HEAD: `<SHA>` (the tip of `<BRANCH>` at dispatch).

## CONTEXT

- Feature or lot: `<slug>`. Branch `<BRANCH>` is pushed to `origin`; pass the branch name, never a hash.
- Read first: `AGENTS.md` § Remote hosts (steps, presets, exit codes) and `tools/gate_steps.txt` (the step
  table). Do not read or copy any other file for this run.
- Hosts: `heziode@paseo-agents` (VPS) and `pc-amd@pc-amd-wsl` (tower) are shared. Heavy steps take
  `/tmp/aclida-heavy.lock`: one heavy job runs per host.
- Gate state: remote `~/remote-gate/<slug>/` on the host; local `~/.cache/aclida-local-gate/<slug>/`, where the slug is
  the branch in lowercase with each run of non-alphanumerics as `-` (`chore/tooling-gates` → `chore-tooling-gates`;
  a detached HEAD → `detached-<sha12>`).
  Each step leaves `<step>.log`, `<step>.rc`, `<step>.meta` and `<step>.runner` (remote also `<step>.pid`).

## DO NOT

- Edit, create or delete any file of the repository (no source, test, doc, requirement, script). No commit,
  no push, no merge, no `git stash`.
- Set or export `PRE_REVIEW_ALLOW`, or add a waiver to `pre-review`. A waiver is a human decision.
- Run `gmake signoff` or write `requirements/signoffs.yaml`.
- Launch a gate by any other route: never `tools/remote_gate.sh`, `tools/local_gate.sh` or `timeout … tools/…`
  directly. Only the two commands of § LAUNCH.
- Run anything in the background: no `&`, `nohup`, `run_in_background`, `Monitor`, or a detached `tail -f`.
- On a shared host, delete nothing (no `rm`, no `trash` of host state), run no `alr toolchain --select`, and
  change nothing outside the slug worktree `~/workspaces/aclida-<slug>`. Never touch the shared clone.
- Remove `/tmp/aclida-heavy.lock`, a `.lock` or an `.owner` file.
- Use `pgrep -f` with a pattern that appears in your own command line: it matches itself.
- End your turn with a promise to report later.

## LAUNCH

Only these two commands. Use the branch name.

```bash
gmake remote-gate REMOTE_ARGS="<user@host> <BRANCH> <steps | closing>"
gmake local-gate LOCAL_ARGS="<steps | closing>"
```

- `closing` is given alone (preset). It already expands `pre-review` with `BASE=main`; do not add arguments.
  Pass `pre-review:BASE=<ref>` only when the orchestrator names the base. Never pass `PRE_REVIEW_ALLOW`.
- Remote resume after an interruption: `gmake remote-gate REMOTE_ARGS="--resume <user@host> <BRANCH> <steps>"`.
  `--resume` reuses a result for the same commit and waits for a running step. Without it, a step still
  running on the slug makes the run exit 3.
- Local has **no** `--resume`. A driver still alive on the state dir refuses a second run (exit 2, `another
  local-gate run holds …`): wait for it (§ WAIT). A relaunch after it ended reruns each requested step; the old
  `<step>.rc` and `<step>.meta` are removed before the step starts (`tools/local_gate.sh:279`).

## WAIT

A runner that ends its turn while a detached gate still runs is never woken up: the Paseo daemon does not wake
it. So the runner waits **in the foreground**, in bounded polls, until every requested step has its `<step>.rc`.

1. Run the launch command in the foreground. If it prints the table, go to § REPORT.
2. **Note the client pid (remote).** Do not background the gate (§ DO NOT): the pid is read from the host
   reservation right after the launch. Its run id is `<epoch>-<pid>-<rand>` (`tools/remote_gate.sh:831`), and the
   pid is the second field. The run id sits in `~/remote-gate/<slug>/.owner` as `run=` (`tools/remote_gate.sh:595`).

   ```bash
   RUN=$(ssh <user@host> 'sed -n "s/^run=//p" ~/remote-gate/<slug>/.owner') && CPID=$(echo "$RUN" | cut -d- -f2)
   echo "client pid: $CPID"
   ```

   `<slug>` is the branch normalised as in § LAUNCH (`chore/tooling-gates` → `chore-tooling-gates`; a bare commit →
   `remote-gate-<short12>`). Local has no such record: use the lock check of step 5.
3. Each call of the loop: check the client first. `kill -0` alone is not proof, since a pid can be reused, so
   also check its command line (remote: `remote_gate.sh`; local is checked by `flock`, step 5):

   ```bash
   kill -0 "$CPID" 2>/dev/null && ps -o args= -p "$CPID" | grep -q remote_gate.sh && echo alive || echo gone
   ```

   A cut call (the agent shell kills a foreground command at about 110 s; observed, not a repository fact) does
   not mean the client died: check it. If the client is alive and no table came, poll again (step 6). If it is
   gone, the gate stopped: do not keep sleeping. Go to step 4 (remote) or step 5 (local). Steps on the host may
   still run.
   **Poll bound:** count the polls across calls. After 30 polls (30 × 20 s = 600 s, the default
   `REMOTE_GATE_RESERVE_TTL`, `AGENTS.md` § Remote hosts) with no new `.rc`, also go to step 4 or 5 and read the
   state. The bound only ends the wait; it does not stop the gate, and `--resume` waits for any live step.
4. **Remote, client dead.** Read the host state of each requested step, then resume. Nothing is re-run by hand.

   ```bash
   ssh <user@host> 'cat ~/remote-gate/<slug>/<step>.rc 2>/dev/null || echo none'        # no .rc: not finished
   ssh <user@host> 'sed -n "s/^head=//p" ~/remote-gate/<slug>/<step>.meta'               # must be the expected <SHA>
   ssh <user@host> 'p=$(cat ~/remote-gate/<slug>/<step>.pid); kill -0 $p 2>/dev/null &&
     ps -o args= -p $p | grep -q "<step>.runner" && echo alive || echo ended'
   ```

   The third line is the detached runner (`<step>.pid` on the host); it is never found with `pgrep`. Then resume with
   the **same** step list as the launch:

   ```bash
   gmake remote-gate REMOTE_ARGS="--resume <user@host> <BRANCH> <step1> <step2>"
   ```

   `--resume` is `tools/remote_gate.sh [--dry-run] [--resume] <user@host> <branch|commit> <step>...` (its
   `--resume` option, header lines 62-65). A step whose `.rc` matches the commit and the command is reused; a live
   step (runner alive) is waited for; any other step runs. On another commit the run is refused (exit 3). The resumed
   run replaces the `run=` token, so take the new client pid again (step 2) if this call is cut too.
5. **Local, client dead.** Local has no `--resume`, and no pid file. Its driver holds `$S/.lock` for its whole life
   (`tools/local_gate.sh:416`); its steps close that fd (`9>&-`, `tools/local_gate.sh:325`). The lock exists only
   when `flock` is installed (`tools/local_gate.sh:414-417`). So the lock tells whether a driver is alive only if
   `command -v flock` succeeds. Without `flock` the state is ambiguous: do not relaunch anything, report it.

   ```bash
   S="$HOME/.cache/aclida-local-gate/<slug>"
   if command -v flock >/dev/null 2>&1; then
     flock -n "$S/.lock" -c true && echo "driver gone" || echo "driver alive"
   else
     echo "no flock: driver state unknown, do not relaunch: report"
   fi
   for s in <step1> <step2>; do printf '%s: ' "$s"; cat "$S/$s.rc" 2>/dev/null || echo "no .rc"; done
   ps -eo pid=,args= | awk -v p="$S/<step>.runner" 'index($0,p) && $0 !~ /awk/'
   ```

   - driver alive: wait (step 6); a relaunch is refused (exit 2).
   - a step with a `.rc`: finished. Do not list it again: a relaunch removes its `.rc` and `.meta`
     (`tools/local_gate.sh:309`) and runs it anew.
   - a step with a `.meta` and no `.rc`, and a line from `ps` (its runner is alive): the step is still running on
     its own. Wait for its `.rc`. Never relaunch it: it would run twice.
   - a step with no `.rc` and no `ps` line: lost (`tools/local_gate.sh` reports `<step> (lost)`) or never started.
     Relaunch only these steps:

   ```bash
   gmake local-gate LOCAL_ARGS="<step-without-rc-1> <step-without-rc-2>"
   ```

   Running a lost step again clears its `(lost)` row. Use explicit step names: never `closing`, which would rerun
   every step.
6. **Bounded poll, one call under 100 s (remote).** Three rounds of 20 s plus the ssh checks. The call prints one
   line when it stops early; if it prints nothing, the results are still pending: repeat the call.

   ```bash
   H=<user@host>; SLUG=<slug>; CPID=<pid from step 2>; STEPS="<step1> <step2>"
   for i in 1 2 3; do
     kill -0 "$CPID" 2>/dev/null && ps -o args= -p "$CPID" | grep -q remote_gate.sh \
       || { echo "client $CPID gone or pid reused: go to step 4"; break; }
     missing=0
     for s in $STEPS; do
       ssh -o BatchMode=yes -o ConnectTimeout=10 "$H" "test -f ~/remote-gate/$SLUG/$s.rc" || missing=1
     done
     [ "$missing" = 0 ] && { echo "all results present: go to § REPORT"; break; }
     sleep 20
   done
   ```

   **Bounded poll (local).** Same shape, no ssh:

   ```bash
   S="$HOME/.cache/aclida-local-gate/<slug>"; STEPS="<step1> <step2>"
   for i in 1 2 3; do
     # A driver killed by SIGKILL leaves no .rc: with flock, stop waiting and go to step 5 (bounded as step 3).
     command -v flock >/dev/null 2>&1 && flock -n "$S/.lock" -c true && { echo "driver gone: go to step 5"; break; }
     missing=0
     for s in $STEPS; do test -f "$S/$s.rc" || missing=1; done
     [ "$missing" = 0 ] && { echo "all results present"; break; }
     sleep 20
   done
   for s in $STEPS; do printf '%s: ' "$s"; cat "$S/$s.rc" 2>/dev/null || echo pending; done
   ```

   Never `pgrep -f`. A `ps` line that matches your own command is the `awk` filter, not a step.
7. **Interrupted heavy step.** A heavy step stopped by a signal keeps `/tmp/aclida-heavy.lock` until its last
   descendant ends (`exec flock -F`, `tools/local_gate.sh`: the lock fd belongs to the command and its descendants).
   The driver writes the step's `.rc` only after its process group is empty. Wait for that `.rc`, then check the lock
   once (`flock -n /tmp/aclida-heavy.lock true`): a descendant that left the process group (`setsid`) is not waited
   for and can keep the lock after the `.rc`. If the lock is still held when your polls end, report it as
   `blocked: heavy lock held by <step>`. Never delete the lock.
8. Do not finish while a requested step has neither `.rc` nor a `lost` row.

## REPORT

One final message. Nothing else.

| step | RC | duration | host | tested HEAD |
|------|----|----------|------|-------------|
| `<step>` | `<rc from the table>` | `<s>` | `<host or local>` | `<head from <step>.meta>` |

Checks you run yourself before you write the table:

- Every `<step>.rc` equals the RC printed in the table.
- The `head=` line of every `<step>.meta` equals `<SHA>`. A different head means the gate tested another commit:
  report it as a failure.
- A row `<step> (lost)` (a `.meta` with no `.rc`, from an earlier driver killed with SIGKILL) is a **failure**.
  The run exits 1 on it, as the remote gate does (`AGENTS.md` § Remote hosts).
  A row `(inherited)` is a step of an earlier run: say so.
- A step interrupted by force (SIGKILL after the grace delay, or a SIGKILLed driver) can leave gprbuild or GNATprove
  intermediates in `obj/` inconsistent. Rerun the gate; if a build then fails without explanation, rebuild the affected
  crate from clean.

Then, in this order:

- **Verdict:** `PASS` only if every requested step has RC 0, the heads match, and no row is lost, inherited or
  blocked. Otherwise `FAIL` with the first failing step.
- **Failing steps:** the last 30 lines of `<step>.log`, verbatim.
- **Refused commands:** every command the allowlist or a hook refused, with the exact message.
- **Files:** `no source edited` (or the list of what you changed, which must be nothing outside `<state>`).
- **Waiver:** `none` (agents never set one).
