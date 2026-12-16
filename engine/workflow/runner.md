# Runner packet

A **runner** is a cheap agent that launches one gate (remote or local), waits for it, and reports the exit
codes. It edits no source. The orchestrator fills the `<…>` fields of the packet below and sends it as the
runner's prompt; the runner starts with a fresh context, so the packet must be self-contained. Heavy gate
steps of a task oracle (`build`, `test`, `e2e`, `prove`, `coverage`) and the `closing` preset go through this
packet; see [`README.md`](README.md) and `.claude/commands/dev.md` (`/dev` step 5).

The runner uses the **detached** mode of the gate (`DETACH=1`): the launch returns in seconds with a run id, and
the runner reads the outcome with bounded wait calls. The foreground mode (no `DETACH`) stays available for humans
and scripts; a runner does not use it, because a foreground command is cut by the agent shell at about 110 s.

---

## GOAL

Run `<steps | closing>` on `<user@host | local>` for branch `<BRANCH>`. Report, for each step, its RC, its
duration, the host and the tested HEAD. Expected HEAD: `<SHA>` (the tip of `<BRANCH>` at dispatch).

## CONTEXT

- Feature or lot: `<slug>`. Branch `<BRANCH>` is pushed to `origin`; pass the branch name, never a hash.
- Read first: `AGENTS.md` § Remote hosts (steps, presets, exit codes) and `tools/gate_steps.txt` (the step
  table). Do not read or copy any other file for this run, except the read-only state files that § WAIT, § DEAD
  and § REPORT name.
- Hosts: `heziode@paseo-agents` (VPS) and `pc-amd@pc-amd-wsl` (tower) are shared. Heavy steps take
  `/tmp/aclida-heavy.lock`: one heavy job runs per host.
- Gate state: remote `~/remote-gate/<slug>/` on the host; local `<root>/<slug>/` (`<root>` is `$LOCAL_GATE_STATE`,
  else `$HOME/.cache/aclida-local-gate`), where the slug is the branch in lowercase with each run of
  non-alphanumerics as `-` (`chore/tooling-gates` → `chore-tooling-gates`;
  a detached HEAD → `detached-<sha12>`). Each step leaves `<step>.log`, `<step>.rc`, `<step>.meta` and
  `<step>.runner` (remote also `<step>.pid`).
- Run state of the detached run (on the machine where the runner runs, not on the host):
  `${ACLIDA_GATE_RUNS:-~/.cache/aclida-gate/runs}/<run-id>/` (`request.json`, `pid`, `lock`, `report`,
  `driver.log`, `final.rc`). Nothing purges it automatically; remove it by hand with `trash`, never `rm`.

## DO NOT

- Edit, create or delete any file of the repository (no source, test, doc, requirement, script). No commit,
  no push, no merge, no `git stash`.
- Set or export `PRE_REVIEW_ALLOW`, or add a waiver to `pre-review`. A waiver is a human decision.
- Run `gmake signoff` or write `requirements/signoffs.yaml`.
- Launch a gate by any other route: never `tools/remote_gate.sh`, `tools/local_gate.sh`,
  `tools/gate_detach.py` or `timeout … tools/…` directly. Only the commands of § LAUNCH and § DEAD.
- Add `--resume` to a command unless § DEAD says so (a dead remote pilot). A live run is never resumed.
- Run anything in the background: no `&`, `nohup`, `run_in_background`, `Monitor`, a detached `tail -f`.
  No `sleep` between tool calls: the waits are the wait commands of § WAIT. The only `sleep` allowed is the bounded
  check of a live local step in § DEAD, inside one call.
- Use `pgrep -f`, or `kill` on a pid. Read state files only where § WAIT, § DEAD or § REPORT name them, read-only.
- Put `$(` or a backquote in `REMOTE_ARGS` or `LOCAL_ARGS`: make expands `$(…)` there (the `$(REMOTE_ARGS)` recipe).
  Their words are names only (host, branch, steps). If one is unclear, stop and report it to the orchestrator.
- On a shared host, delete nothing (no `rm`, no `trash` of host state), run no `alr toolchain --select`, and
  change nothing outside the slug worktree `~/workspaces/aclida-<slug>`. Never touch the shared clone.
- Remove `/tmp/aclida-heavy.lock`, a `.lock` or an `.owner` file.
- Move a gate out of its process group or session (no `systemd-run`, no `setsid`, no new cgroup). A detached run
  lives in the cgroup of the agent daemon (see § DEAD).
- End your turn while the state is `running`, or with a promise to report later. The one exception is the
  handoff at the call ceiling (§ WAIT): a final report headed `HANDOFF: …`, never a promise.

## LAUNCH

Only these two commands. Use the branch name. Both return in a few seconds.

```bash
gmake remote-gate DETACH=1 REMOTE_ARGS="<user@host> <BRANCH> <steps | closing>"
gmake local-gate DETACH=1 LOCAL_ARGS="<steps | closing>"
```

- Output: `state=accepted run=<id>` and a `wait:` line naming the wait command (`run` is 32 hex characters).
  Exit 0. Keep the run id; every later call uses it.
- Exit 1: the pilot did not start (`the detached run did not start`). Its `driver.log` is named on the
  screen. Report it and stop; do not launch again.
- Exit 2: a refusal before any run (usage, unknown step, `--detach needs an absolute state dir`, dirty local
  checkout, missing `python3` or `flock` for a heavy step, or a local state dir held by a live driver:
  `another local-gate run holds …`). No run was created. Fix the arguments if they are wrong; otherwise report.
- The commit is frozen at the launch. Remote: a branch that moves before the pilot starts the gate ends the run
  `failed gate_rc=3`, with nothing pushed. Local: a HEAD that moves ends it the same way. The waits report it; the
  runner does not relaunch.
- `closing` is given alone (preset). It already expands `pre-review` with `BASE=main`; do not add arguments.
  Pass `pre-review:BASE=<ref>` only when the orchestrator names the base. Never pass `PRE_REVIEW_ALLOW`.
- Local has no `--resume`, and no `DETACH` route to it. A relaunch on a state dir whose driver is alive is refused
  (exit 2). A relaunch after the driver ended reruns each requested step; the old `<step>.rc` and `<step>.meta`
  are removed before the step starts.
- Without `flock` (macOS without util-linux) a local run has no state lock: a second launch is not refused. The
  runner then does not launch a second run on the same slug.

## WAIT

Every wait is one call of the make target below, with the run id from the launch. It never runs `ssh` and
never sleeps on its own: the wait itself polls for up to 90 s.

```bash
gmake remote-gate-wait RUN=<id> WAIT_SECONDS=90     # after a remote launch
gmake local-gate-wait RUN=<id> WAIT_SECONDS=90      # after a local launch
```

- One call per tool call. Each call stays under 100 s of the agent shell.
- **Decide on the `state=` line only**: the line that starts with `state=` (`state=<s> run=<id> [gate_rc=<n>]`;
  `grep '^state='`). For a terminal state other than `ok`, `make` then prints `gmake: *** [Makefile:…] Error <n>`:
  ignore it. `make` exits 0 for `ok` and `running`, 2 for the others; that exit code is not the verdict.
- `state=running`: call again (same command). Do not end the turn.
- `state=ok` or `state=failed`: the gate table (remote) or the step lines (local) were printed above the `state=` line,
  and are printed again on every call. Go to § REPORT. `failed` is a result, not a reason to relaunch.
- `state=dead`: go to § DEAD.
- `state=unknown`: the run id is not under the run state dir (typo, or `ACLIDA_GATE_RUNS` differs). Report it;
  do not relaunch.
- **Call ceiling = handoff.** Count the wait calls of the run (wait calls only, not the local loops of § DEAD).
  A single step: 60 calls (about 90 min). `closing`: 150 calls (about 3.75 h; a closing takes about 1 h, and the
  VPS takes longer). At the ceiling with `state=running`, and only then, you may end your turn. It is a handoff,
  not a failure and not a block. The gate keeps running; nothing is relaunched or resumed. Send the final report
  of § REPORT with, on its first line, `HANDOFF: run <id> still running after <n> waits`, and the exact wait
  command (`gmake <kind>-gate-wait RUN=<id> WAIT_SECONDS=90`, `<kind>` = `remote` or `local`). The orchestrator
  gives the wait of the same run id to a fresh runner. The wait is re-entrant and starts no step.

## DEAD

`state=dead` means the detached pilot ended without a result: no `final.rc`, and no process holds its run lock
(`tools/gate_detach.py`, `dead_lines`). The wait prints the next command. The usual cause is a restart of the
agent daemon (Paseo): the agents, their builds and the detached pilot run in the systemd cgroup of `paseo.service`,
so a cgroup kill (for example an OOM kill) ends them all, the new session included (decided fact, recorded in
`workflow/gate-detach/notes.md`). The runner does not try to leave that cgroup.

**Remote (`dead` with a `resume:` line).** The host steps are detached on the host, so they may survive the pilot.
Run the printed command as it is. It is `gmake remote-gate DETACH=1 REMOTE_ARGS='--resume …'`: it gets a **new**
run id. It reuses each step whose result matches the commit, waits for each live step, and runs the others.
Take the new id and go back to § WAIT. This is the only case where `--resume` is used by a runner. The count of
resumes goes in the report (expected 0).

**Local (`dead` with a `lire … .rc` line).** No `--resume` exists locally, and the steps ran in the same cgroup as
the pilot: they may have died with it. Check each requested step in the state dir
`<root>/<slug>/` (`<root>` as in § CONTEXT; the directory that the `lire …` line of `dead` names):

```bash
S="${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}/<slug>"
for s in <step1> <step2>; do printf '%s: ' "$s"; cat "$S/$s.rc" 2>/dev/null || echo "no .rc"; done
ps -eo pid=,args= | awk -v p="$S/<step>.runner" 'index($0,p) && $0 !~ /awk/' # empty: no runner alive
```

- A step with a `.rc`: finished. Do not list it again.
- A step with no `.rc` and a live runner (the `ps` line is not empty): still running. Wait for its `.rc` with the
  bounded loop below; never relaunch it, it would run twice.
- A step with no `.rc` and no live runner: lost (or never started). Relaunch only these steps, with explicit names,
  never `closing`:

  ```bash
  gmake local-gate DETACH=1 LOCAL_ARGS="<step-without-rc-1> <step-without-rc-2>"
  ```

  This is a new run id: go back to § WAIT with it. Running a lost step again clears its `(lost)` row.
- Without `flock` on the machine there is no lock to read: report the state, do not relaunch.

Bounded loop for a live local step (one call, under 100 s; no ssh):

```bash
S="${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}/<slug>"; STEPS="<step1> <step2>"
for i in 1 2 3 4; do
  missing=0; for s in $STEPS; do test -f "$S/$s.rc" || missing=1; done
  [ "$missing" = 0 ] && { echo "all results present"; break; }
  sleep 20
done
for s in $STEPS; do printf '%s: ' "$s"; cat "$S/$s.rc" 2>/dev/null || echo pending; done
```

Count these loops in the report. They do not count toward the ceiling of § WAIT (wait calls only).

**Interrupted heavy step.** A heavy step stopped by a signal keeps `/tmp/aclida-heavy.lock` until its last
descendant ends (`exec flock -F`, `tools/local_gate.sh`: the lock fd belongs to the command and its descendants).
The driver writes the step's `.rc` only after its process group is empty. Wait for that `.rc`, then check the lock
once (`flock -n /tmp/aclida-heavy.lock true`): a descendant that left the process group (`setsid`) is not waited for
and can keep the lock after the `.rc`. If the lock is still held when the waits end, report it as
`blocked: heavy lock held by <step>`. Never delete the lock.

## REPORT

One final message. Nothing else. At the call ceiling (§ WAIT) it starts with the line
`HANDOFF: run <id> still running after <n> waits` and the wait command. It then gives only the `run=` lines, the
`wait calls` and `resumes` lines, and the verdict `HANDOFF`; skip the table and the checks below.

| step | RC | duration | host | tested HEAD |
|------|----|----------|------|-------------|
| `<step>` | `<rc from the table>` | `<s>` | `<host or local>` | `<head from <step>.meta>` |

Checks you run yourself before you write the table (read-only: `cat`, `grep`, `ssh <user@host> cat …`; write nothing):

- Every `<step>.rc` equals the RC printed in the table. The table of a remote run is the one printed by the last
  `state=ok|failed` wait; on the host it is `~/remote-gate/<slug>/<step>.rc`, and on this machine it is
  `<root>/<slug>/<step>.rc` (`<root>` as in § CONTEXT).
- The `head=` line of every `<step>.meta` equals `<SHA>`. A different head means the gate tested another commit:
  report it as a failure.
- A row `<step> (lost)` (a `.meta` with no `.rc`, from an earlier driver killed with SIGKILL) is a **failure**.
  The run exits 1 on it, as the remote gate does (`AGENTS.md` § Remote hosts).
  A row `(inherited)` is a step of an earlier run: say so.
- A step interrupted by force (SIGKILL after the grace delay, or a SIGKILLed driver) can leave gprbuild or GNATprove
  intermediates in `obj/` inconsistent. Rerun nothing from here. Report the forced interruption and this possible
  effect to the orchestrator, who decides. Any rerun goes through § DEAD (steps with no `.rc` only), on instruction.

Add these lines after the table:

- `run=<id>` of every run launched (the first, and each resume or relaunch), and the final `state=` of each.
- `wait calls: <n>` (the wait calls and the local loops of § DEAD), and `resumes: <n>` (expected 0; a
  `--resume` is allowed only after `dead`).

Then, in this order:

- **Verdict:** `PASS` only if every requested step has RC 0, the heads match, and no row is lost, inherited or
  blocked. Otherwise `FAIL` with the first failing step. `blocked: …` when a lock stopped the run. `HANDOFF` (not
  PASS) at the call ceiling: the run is unfinished, so it has no result table.
- **Failing steps:** the last 30 lines of `<step>.log`, verbatim (remote: read it on the host; the wait already
  printed the driver tail when the state is `failed`).
- **Refused commands:** every command the allowlist or a hook refused, with the exact message.
- **Files:** `no source edited` (or the list of what you changed, which must be nothing outside the run state).
- **Waiver:** `none` (agents never set one).
