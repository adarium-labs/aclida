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
2. If the call is cut (the agent shell kills a foreground command at about 110 s; observed, not a repository
   fact) or the driver exits without the table:
   - remote: run the same command again with `--resume` (§ LAUNCH). Do not start a fresh run.
   - local: do not relaunch. Poll (step 3) until every requested step has its `.rc`.
3. Poll loop, one call per poll, each call under 100 s. Replace `<state>` and `<step>`:

   ```bash
   S=<state>; for i in $(seq 1 4); do test -f "$S/<step>.rc" && break; sleep 20; done
   test -f "$S/<step>.rc" && cat "$S/<step>.rc" || echo "pending: <step>"
   ```

   Repeat the call while it prints `pending`. Read `<state>` from § CONTEXT.
4. Liveness, when needed: `ps -p <pid>` with the pid written in the state files. Never `pgrep -f`.
5. **Interrupted heavy step.** A heavy step stopped by a signal keeps `/tmp/aclida-heavy.lock` until its last
   descendant ends (`exec flock -F`, `tools/local_gate.sh`: the lock fd belongs to the command and its descendants).
   The driver writes the step's `.rc` only after its process group is empty. Wait for that `.rc`, then check the lock
   once (`flock -n /tmp/aclida-heavy.lock true`): a descendant that left the process group (`setsid`) is not waited
   for and can keep the lock after the `.rc`. If the lock is still held when your polls end, report it as
   `blocked: heavy lock held by <step>`. Never delete the lock.
6. Do not finish while a requested step has neither `.rc` nor a `lost` row.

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
