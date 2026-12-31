# Run the CI Workflow Locally (`act`)

The GitHub Actions workflow (`.github/workflows/ci.yml`) is the release gate:
requirements, every crate build, every AUnit suite,
e2e, format/.pot drift, traceability, coverage and the SPARK flow baseline. A
push is a 20-minute round trip per fix, so the workflow is validated here first
with [`act`](https://github.com/nektos/act), which runs the same YAML in the
same kind of container.

## Problem

You changed `ci.yml`, a `tools/ci/*.sh` script or a gate the workflow calls, and
you need to know whether a real runner would pass — without pushing.

## Prerequisites

- **Docker** running (`act` uses the daemon directly).
- **`act`**: `brew install act` (validated with act 0.2.89).
- **Python 3** on the host, for resolving `ACT_STAGE` before creating it.
- **The runner image**: `docker pull --platform linux/amd64 \
  catthehacker/ubuntu:act-24.04` (see "Why amd64" below).
- **GNU make 4+** on the host: `brew install make`. The workflow's steps call
  bare `make`, which inside the Ubuntu 24.04 container is GNU make 4.3 — but a
  host-side `gmake` is still what you reproduce failures with.

## Steps

### 0. Pick the subset you need

The workflow no longer runs everything on every event: a push runs five jobs,
a pull request runs the full matrix (see the
[CI pipeline reference](../reference/ci-pipeline.md)). `act` replays a chosen
event, so say which one you are validating. A run always costs at least the
`plan` job (1 billable minute); a regular push is at least 6. `plan` checks out
`tools/ci` only, so a plan-only validation here (`run-local.sh plan`) still
copies the whole tree — act does not model `sparse-checkout`:

| Goal | Command |
|---|---|
| what a push will run | `gmake ci-local-fast` (or `tools/ci/run-local.sh push-all`) |
| the full matrix | `gmake ci-local-full` |
| one job, in the push fixture | `tools/ci/run-local.sh text-io-gates` |
| one job, in the pull-request fixture | `tools/ci/run-local.sh --event pull_request report` |
| what each event *would* select, no container | `gmake ci-local-plan` |

`--event` takes `push` (default), `pull_request`, `workflow_dispatch` and
`schedule`; `--input name=value` passes a `workflow_dispatch` input, so
`--event workflow_dispatch --input full=false` replays a manual subset run.

### 1. Run one job

```bash
tools/ci/run-local.sh text-io-gates        # cheapest first
tools/ci/run-local.sh requirements
tools/ci/run-local.sh build-crates
```

The script logs to `/tmp/act-logs/<job>.log` and prints the tail of the log on
failure. `--list` shows the job ids. `all` is one invocation of the whole
workflow, so the `needs` graph and the plan's `if:` scheme run as they do on a
runner (one job at a time, see below); named jobs run in the order given and
stop at the first failure unless `--continue` is passed.

### 2. Read the failure, decide what it is

Every failure is one of two things:

- **(a) a real CI bug.** GitHub would hit it too. Fix `ci.yml`, the
  `tools/ci/*` script or the gate itself, verify with
  `tools/ci/run-local.sh <job>`, and commit.
- **(b) an `act` artefact.** The workflow is correct and GitHub passes; only
  the emulation fails. Document it in the table below and work around it in
  `.actrc` or in this script — never by weakening `ci.yml`.

The distinguishing question: does the failing step depend on a GitHub service
(runner capability, cache persistence, an artifact upload) or on the exact
container the runner uses? If yes, suspect (b) first. A `run:` step that fails
on a shell command or a missing tool is almost always (a): both environments
are Ubuntu 24.04 with the same packages.

### 3. Iterate cheaply

`act` runs one job per invocation and the script stops at the first failure.
Run only the failing job until it passes, then the next. `--keep` leaves the
container up (`--reuse`) when you need to inspect it.

## How the script emulates a runner

| Concern | What the script does | Why |
|---|---|---|
| Checkout | `git init` snapshot of the **working tree** (tracked files at their current content + untracked-unignored files), one commit, in `/tmp/act-src` | A Paseo/`git worktree` checkout has a `.git` **file** naming a host path the container cannot reach, so `git diff --exit-code` steps (migration map, `make format`) would all fail. The snapshot also lets an uncommitted fix be tested before it is committed. |
| `origin/main` | full-history import into the snapshot's `.git` | `check-spark-mode`, `test-ci-plan`; see below |
| Copy, not bind | `act` default (no `--bind`) | `tools/ci/checkout-siblings.sh` creates `.ci-siblings` and `ln -sfn` links into the checkout's parent; Alire writes `~/.local/share/alire` and per-crate `obj/`/`lib/`. All of it stays in the container. |
| Image | `catthehacker/ubuntu:act-24.04` | The `full-*` image preinstalls a large tool set; this workflow installs what it needs (Alire, uv, gnatcov, gnatformat, bbt), so the small image matches the runner more closely. |
| Architecture | `--container-architecture linux/amd64` | GitHub's `ubuntu-latest` is x86_64 and Alire publishes `gnat_native` binaries for x86_64-linux and (15.1.2+) aarch64-linux. Forcing amd64 matches the runner; it is emulated on Apple Silicon (about 3-5x slower than native, most visible in the GNAT compiles). |
| Caches | `--cache-server-path /tmp/act-cache` | `actions/cache` works within one `act` run but does not persist the way a GitHub cache does. Never treat a cache hit here as evidence about GitHub's cache keys. The build-tree entries (`docs/guide/reference/ci-caching.md`) have the same caveat: a cold-then-warm pair inside one invocation proves the key and the `-s -m -m2` reuse, not GitHub's eviction or scope rules. |
| Cache scope | one cache directory per `--arch` (`/tmp/act-cache/<arch>`), because act replays a key saved by another architecture — an amd64 `alr` binary then fails inside an arm64 container with `Dynamic loader not found: /lib64/ld-linux-x86-64.so.2` | GitHub keys caches by `runner.os`/`runner.arch` |
| Artifacts | `--artifact-server-path /tmp/act-artifacts` | `actions/upload-artifact` needs a server; the files land there instead of on GitHub. |
| Secrets | none | The workflow uses no secrets and declares `permissions: contents: read`; the `plan` job widens its own token to `actions: read` and `pull-requests: read` for two read-only API calls. Under act the token is a dummy and those calls fail, which the plan treats as "run" (see the `plan` row above). |

Configuration lives in `.actrc` (image, architecture), which `act` reads from
the directory the script runs it in. The script also takes a machine-wide
`mkdir` lock (`/tmp/act-run.lock`): act names containers after the workflow
and job and binds its artifact/cache servers on fixed ports, so two
invocations collide even with separate staging directories.

## Act versus GitHub

Validated locally by `tools/ci/run-local.sh all`; "GitHub-only" items cannot be
proven here and are the residual risk of the first real push.

Triggers: see the [CI pipeline reference](../reference/ci-pipeline.md). Two of
them depend on the plan step's read-only API calls, which `act` cannot make (no
token): `act push` of a commit that selects jobs always takes the "no open pull
request" branch (a docs-only last commit selects none, with or without one), and
`act schedule` always takes the "branch moved" branch. Validate the decision
itself with `gmake ci-local-plan`, which runs `tools/ci/ci_plan.sh` without a
container and without network. `gmake test-ci-plan` checks the same decisions
per event, against the reference `ci_plan.sh`, and prints the table; it runs in
`gmake pre-review` and in the CI `text-io-gates` job. `gmake test-run-local-stage`
(the staging of `run-local.sh`, no `act`) also runs in `gmake pre-review`.

| Area | Under `act` | Only a real runner proves |
|---|---|---|
| YAML schema, job graph, needs/stages | yes (`act -l`, real run) | — |
| `plan` `if:` scheme (`--event`) | yes: subset on `push`, full on `pull_request` | open-PR and schedule API reads |
| `run:` steps, gate scripts, builds, tests | yes, in Ubuntu 24.04 | exact runner image patch level |
| `alire-project/setup-alire@v4` (composite) | yes, composite steps run | its `actions/cache` restore and the `runner.arch` it sees |
| `astral-sh/setup-uv@v6`, `actions/checkout@v4` | yes | — |
| `runs-on` via `vars.ACLIDA_RUNNER_LABELS` | the variable resolves to `ubuntu-latest` unset; a `self-hosted` label needs `-P` and is not modelled | that a real tagged runner picks the job up |
| `actions/cache@v4` key/restore semantics | yes, across invocations: `--cache-server-path /tmp/act-cache` keeps the entries on disk, and the script binds the server to loopback (`--cache-server-addr`) because the default bridge address is unreachable from a host-network container — without that bind, saves fail with `reserveCache failed: Request timeout` and every run looks cold | cache scope rules (per-branch), eviction, the 10 GB limit |
| Concurrency group, `cancel-in-progress` | no (no queue) | push races, the scheduled run's separate group |
| `permissions:` | not enforced | a step needing a token scope; the `plan` job's `actions: read` |
| push last-commit diff; `pull_request` `paths-ignore` | not modelled: the snapshot is one root commit | doc-only push: `plan` only |
| `timeout-minutes` | not enforced | a hung step being killed |
| Artifact upload (report, flow output) | writes to `/tmp/act-artifacts` | the upload API and retention |
| Matrix `fail-fast: false` | one variant per invocation (`--matrix term:dumb`); `all` runs the real fan-out | — |
| Job concurrency | `all` runs one job at a time: eight parallel emulated GNAT builds exhausted the host (`gnat1: Killed signal terminated program`) | the runner fleet's parallelism |
| GitHub-hosted runner CPU/disk/network | local machine, emulated amd64, one job at a time (`all` passes `--concurrent-jobs 1`) | timeouts, download flakiness, the real per-job parallelism |
| macOS/Windows runners | not modelled | n/a (the workflow is linux-only today) |

**`origin/main` in the snapshot.** The snapshot keeps its one root commit, so `HEAD` has no parent. The
`origin/main` ref is copied from the checkout's `refs/remotes/origin/main` with its full history, so the steps
that compare against it (`check-spark-mode BASE=origin/main`, `test-ci-plan`) resolve the same commits as on
GitHub. The import is a snapshot of the checkout's local ref: a local `origin/main` that is behind the remote
is stale, and the local checkout's `origin/main` is the one that counts. When the checkout has no
`refs/remotes/origin/main`, or the copy fails, the script prints a `run-local: ERROR:` line naming the cause.
The other jobs keep their staging, and the step that needs `origin/main` fails on its own. There is no
fallback to `main` or to `HEAD`. `gmake test-run-local-stage` checks the import without running act.

## Pre-push hook

`tools/git-hooks/pre-push` runs the push subset before a push leaves the
machine, and prints what that push costs on GitHub. It is not installed
automatically:

```bash
git config core.hooksPath tools/git-hooks     # enable (this clone only)
ACLIDA_SKIP_PRE_PUSH=1 git push               # bypass one push
git config --unset core.hooksPath             # disable
```

It exits non-zero when `act` is missing rather than silently letting the push
through; use the skip variable to push from a machine without `act`.

## Jobs validated locally (2026-10-29)

All 12 job runs passed under act 0.2.89 on the Ubuntu 24.04 image with
amd64 emulation on an Apple M5 Max. This includes both e2e matrix variants,
Run `all` with `--concurrent-jobs 1`
as shown above.

The times below sum each job's top-level step durations (nested
`setup-alire` composite durations excluded) from this run's act log,
`/tmp/act-logs/workflow.log`, recorded in `/tmp/act-logs/job-times.json`;
`backend-gates` and `prove-flow` come from their own re-run logs
(`backend-gates.log`, `prove-flow.log`). `backend-gates` is a retired job: its backend matrix was removed with
ADR-0045 (lot U1), so `ci.yml` no longer has it and the row below is a dated record. They include setup and cache
activity, and the re-runs paid a cold Alire install, so a re-run time is not
comparable with a warm cache hit.

| Job | Result | Time |
|---|---|---|
| `text-io-gates` | pass | 4.5 s |
| `requirements` | pass | 102.0 s |
| `build-crates` | pass | 167.7 s |
| `unit-tests` | pass | 333.1 s |
| `backend-gates` (retired, removed in lot U1) | pass | 1446.3 s |
| `e2e (TERM=dumb)` | pass | 2044.4 s |
| `e2e (TERM=xterm-256color)` | pass | 2051.8 s |
| `format-check` | pass | 910.1 s |
| `pot-check` | pass | 635.4 s |
| `trace-check` | pass | 623.0 s |
| `report` | pass | 2508.0 s |
| `prove-flow` | pass | 1145.8 s |

The full invocation passed 10 of its 12 jobs. `backend-gates` (retired) and `prove-flow`
failed inside "Set up job", cloning `alire-project/setup-alire@v4`
(`dial tcp: lookup github.com: i/o timeout`, a transient host DNS outage)
before any workflow step ran; both were re-run one at a time and passed.
Treat an action-download failure this way: retry the single job with
`tools/ci/run-local.sh prove-flow` instead of touching `ci.yml`.

## Troubleshooting

**Fresh client reports `aclida.ads` not found:** check
whether `alr with` actually added the dependency. On Linux, solving the
transitive `simple_components` system dependencies (`libgnutls`, `unixodbc`)
can time out with an incomplete solution. `alr -n with` then answers its
confirmation with **No**, prints `No changes applied`, and returns zero.
The resulting client has no dependencies: `alr show --solve` lists only
`client`, and `alr printenv` sets `GPR_PROJECT_PATH` to the client directory
alone. `gprls -v -P client.gpr` consequently lists only client and runtime
sources. The unit it names, `aclida.ads`, belongs to `libs/common/src`, imported through
`aclida_style.gpr`; the relative source directory is not the cause.

This is a real probe setup defect, also possible on GitHub's Linux runners.
`tools/check_client_no_ada2022.sh` uses `alr -f with` to accept the proposed
solution, checks that the dependency was recorded, then requires the client
to build and run. Missing dependencies actually needed by the client still
fail that build. Build failures now print the solution and environment.

**A job fails in `Set up job` while cloning an action:** act resolves every
`uses:` action from GitHub at run time, so a transient DNS or network failure
shows up as `Get "https://github.com/.../info/refs?service=git-upload-pack":
dial tcp: lookup github.com: i/o timeout` and the job never reaches its first
step. Nothing in `ci.yml` is involved; re-run that job once
(for example `tools/ci/run-local.sh prove-flow`). Both jobs that failed this way in the
recorded run (`backend-gates`, retired, and `prove-flow`) passed on a re-run.

- `image found but platform does not match` — the local image is arm64 but
  `.actrc` asks for amd64. `docker pull --platform linux/amd64
  catthehacker/ubuntu:act-24.04`.
- `fatal: not a git repository` in a `run:` step — act ran from the live
  worktree instead of the staged snapshot; run through
  `tools/ci/run-local.sh`, not `act` directly.
- A step that works on GitHub but not here: check the table above before
  touching `ci.yml`; report it as an act artefact.
