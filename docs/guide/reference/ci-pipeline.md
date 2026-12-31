# CI Pipeline

What `.github/workflows/ci.yml` runs, from which event, on which runner, and
what it costs. The policy lives in one place — `tools/ci/ci_plan.sh` — and the
workflow only asks it which jobs to run: every job's `if:` is
`contains(needs.plan.outputs.jobs, ',<id>,')`.

The `plan` job runs on **every** triggering event, including the ones that
select no job, so it is the floor of every run's bill. GitHub bills each
started job at a 1-minute minimum:

| Push | Runs | Billable minutes |
|---|---|---|
| docs-only last commit (`tools/ci/paths_ignore.txt`), open PR or not | `plan` only (`mode=docs-only`) | **≥ 1** |
| other paths, open PR on branch | `plan` + the five subset jobs (`mode=none`) | **≥ 6**, ~30 observed |
| any other | `plan` + the five subset jobs (`mode=fast`) | **≥ 6**, ~30 observed |

A doc-only push starts the run because the `push` trigger carries no
`paths-ignore` (see [Decisions](#decisions)); its one billed minute is `plan`.

`plan` is kept as cheap as a job can be: a sparse checkout of `tools/ci` only,
`fetch-depth: 2` (the pushed commit and its first parent, the two commits its
diff reads), and `timeout-minutes: 2`. The 1-minute preflight is accepted
as the price of one place holding the trigger policy (see
[Decisions](#decisions)). Checked: `tools/ci/ci_plan.sh` resolves all four
events from a tree containing nothing but `tools/ci` (bash, curl and python3
are on the runner image).

## Triggers

| Event | Filter | Jobs |
|---|---|---|
| `push` | any branch, **only** branches (`branches: ['**']`: no tags); the **last commit** decides (see below) | push subset |
| `pull_request` | `branches: [main]`; same `paths-ignore` | full matrix |
| `workflow_dispatch` | input `full` (default `true`), input `only` (job ids, optional) | full matrix, or the subset with `full=false`, or just `only` and its dependencies |
| `schedule` | `0 4 * * 1` (weekly, Monday 04:00 UTC); nothing runs when the default branch has not moved since the last *successful* scheduled run | full matrix |

```mermaid
flowchart TD
    E{event} -->|push| P[plan]
    E -->|pull_request| P
    E -->|workflow_dispatch| P
    E -->|schedule weekly| P
    P -->|mode=docs-only| N[nothing runs]
    P -->|mode=fast| F[push subset]
    P -->|mode=none, open pull request| F
    P -->|mode=full| A[full matrix]
    F --> F1[text-io-gates]
    F1 --> F2[build-crates]
    F2 --> F3[unit-tests]
    F2 --> F4[prove-flow]
    F --> F5[requirements]
    A --> A0[text-io-gates]
    A0 --> A1[build-crates]
    A1 --> A2[unit-tests]
    A1 --> A4[e2e dumb + xterm]
    A1 --> A5[format-check]
    A1 --> A6[pot-check]
    A1 --> A7[trace-check]
    A1 --> A8[report]
    A1 --> A9[prove-flow]
    A --> A10[requirements]
```

The two sets, in dependency order (`tools/ci/ci_plan.sh`):

| Set | Jobs |
|---|---|
| push subset | `text-io-gates`, `requirements`, `build-crates`, `unit-tests`, `prove-flow` |
| full matrix | push subset + `e2e` (2 variants), `format-check`, `pot-check`, `trace-check`, `report` |

A push whose last commit changes a file the e2e step reads (the guide page
`docs/guide/how-to/convert-text-at-the-boundary.md`, or anything under
`libs/common/examples/`) adds `e2e` to the push subset, so that a push without
an open pull request runs the scenarios that check the page and the crate. A
pull request always runs the full matrix.

Both sets are dependency closed: `build-crates` needs `text-io-gates`, and
everything Alire-based needs `build-crates`. A job never waits on a `needs:`
that the plan skipped, because the plan never selects a job without its
dependencies.

### Tags trigger nothing

`on.push` carries `branches: ['**']`. That is what keeps a `git push origin
vX.Y.Z` from starting the workflow, and it matters for more than cost:
`paths-ignore` and `paths` filters are **not evaluated for tag pushes**, so
without the `branches` filter a release tag would start the workflow, and its
plan would judge the tagged commit like a push: a documentation-only tag would
select nothing, a code tag the whole push subset, for a commit the pull request
already matrix-tested. A release commit was matrix-tested by the pull request that
merged it; to re-check one, run *Actions → CI → Run workflow* on the tagged
commit. The pre-push hook skips tags because of this filter — if `branches`
were ever dropped, that skip would silently stop being true.

## Why a push is cheap and a pull request is not

GitHub Free bills per minute of runner time; a full matrix from this repository
costs about 370 billable minutes (Linux multiplier 1×), against a 2,000-minute
monthly allowance. A push therefore runs only the jobs that catch the
mistakes a push actually makes: the cheap static gates, the crate build, the
AUnit suite and the SPARK flow baseline (~29 minutes; the floor is 6, because
`plan` and each job bill at a 1-minute minimum). Everything slow — the five
e2e, format/.pot drift, traceability, coverage — is the pull
request's job, where it runs once per review instead of once per commit.

Costs below are the observed billable minutes of run `41124901997` (a full
push, before the per-crate build caches of the caching task landed):

| Job | Billable minutes | Timeout |
|---|---|---|
| `text-io-gates` | 1 | 10 |
| `requirements` | 1 | 20 |
| `build-crates` | 8 | 40 |
| `unit-tests` | 17 | 70 |
| `prove-flow` | 2 | 45 |
| **push subset** | **≈ 29** | |
| `e2e (TERM=dumb)` | 49 | 130 |
| `e2e (TERM=xterm-256color)` | 41 | 130 |
| `format-check` | 54 | 140 |
| `pot-check` | 29 | 90 |
| `trace-check` | 49 | 120 |
| `report` | 54 | 150 |
| **full matrix** | **≈ 370** | |

Billable minutes are run `41124901997`, before the per-crate build caches
(`cache-build`, see [CI Build-Tree Caching](ci-caching.md)); a warm run is
shorter, and the warm/cold difference is largest in the jobs that compile —
`build-crates`, `unit-tests`, `prove-flow`.

Timeouts are sized for a **cold** run — the case the cache cannot shorten, and
the one that must never be killed mid-flight. They are deliberately not 1.5×
the billable figure: 1.5× a warm number can be *below* the cold wall time
(the flow job is about twenty minutes cold and about two warm). A timeout
bounds a hang; it is not a performance assertion. GitHub's default is six
hours, which is why every job sets one.

## Concurrency

```yaml
concurrency:
  group: ${{ github.event_name == 'schedule' && 'ci-nightly' || format('ci-{0}', github.ref) }}
  cancel-in-progress: ${{ github.event_name != 'schedule' }}
```

- A push or pull request supersedes the previous run **of the same ref**: the
  newer commit is the interesting one.
- The scheduled run gets its own group, `ci-nightly`, and never cancels. It
  shares `refs/heads/main` with every push to main, and in the shared group the
  next push would kill it mid-run. A cancelled run saves no `actions/cache`
  entry, and a cancelled scheduled run is not a *successful* one, so the next
  week's run would compare against an older `head_sha` and run the full matrix
  again — for nothing.
- Two scheduled runs cannot overlap: one fires per week. If one overran, the
  next would queue in the same group instead of cancelling it.

A cancelled run loses only the `actions/cache` entries it restored, which the
next run rebuilds. No artifact of a cancelled run feeds anything.

## When the run does nothing

One case selects no job, so the run ends at `plan`:

- **push whose last commit changes nothing, or only ignored paths**
  (`mode=docs-only`) — the diff of the pushed commit against its first parent
  (the empty tree for a root commit) has no gated file. This is decided first,
  so it holds with or without an open pull request, as main's push trigger
  (`paths-ignore`) starts no run for such a commit. No API call: the
  decision reads the clone. An unreadable diff (the parent is not in the clone,
  a git error) keeps the push subset: it never selects no job.

Two cases are reported as `mode=none`, and their job sets are not empty. They
are kept as main decides them:

- **push whose last commit changes other paths, to a branch with an open pull
  request** (`mode=none`, jobs = the push subset). The pull request run tests
  the same commit with the full matrix. One
  read-only call decides it (`GET /repos/{repo}/pulls?state=open&head=owner:branch`).
  If the call fails, the answer is "no open pull request", which costs an extra
  subset run rather than a missed gate.
- **scheduled run with an unchanged default branch** (`mode=none`, jobs = the
  full matrix). The last *successful* scheduled run has the same `head_sha` as
  the one being started
  (`GET /repos/{repo}/actions/workflows/ci.yml/runs?event=schedule&status=success&branch=main&per_page=1`).
  The decision does not skip anything: the job set stays the full matrix, as on
  main. The mode name says "none", the jobs say otherwise, and this page reports
  the jobs.

Both calls are reads, authorised by the run's own `GITHUB_TOKEN`. The workflow
default is `permissions: { contents: read }`; the `plan` job widens its own to
`actions: read` and `pull-requests: read`, which is exactly what the two calls
need. On a fork's pull request the token is read-only and scoped to the base
repository anyway, so the worst case is a failed call, and a failed call means
"run the subset".

A scheduled run that cannot read the API (a permissions regression, an outage)
runs the full matrix. Skipping one is an optimisation; the pull request gate is
the one that must never be skipped.

## The minute budget

Three runs cost minutes: the push subset, the pull request matrix and the
scheduled matrix. Per-run floors are in the table above (a push is never free
: a doc-only push starts `plan`, so it costs at least one minute). On a month with 40 pushes
and 10 pull requests, the pushes are ≥ 240 and ~1,160 observed minutes, and
the pull requests are a full matrix each — ~3,700 cold, ~2,200 at the caching
task's warm estimate. **The cold full matrix does not fit a 2,000-minute month
at that volume.** What makes it affordable is not the trigger split but what is
layered under it: per-crate build caches shrink a warm matrix (see
[CI Build-Tree Caching](ci-caching.md)), and the opt-in self-hosted runner
removes the bill for what it runs. The split sets the ordering — the cheap gate
on every push, the expensive one once per review.

## Decisions

Two calls here are policy, not mechanism, and both have a condition under which
they should change.

### The `plan` preflight costs 1 minute per run — accepted

Every triggering event pays for `plan`, even when it then runs nothing. The
alternative is the trigger policy duplicated into `if:` conditions on a dozen
jobs, or a composite action per job — either way the policy stops being one
readable file with a test (`gmake ci-local-plan`). One minute per push is a
noise-level cost against the ~30 the subset costs. A doc-only push pays it too,
since the push trigger no longer carries `paths-ignore` (see the next decision).

### A push is decided by its last commit — accepted

A push is judged by the diff of its last commit against that commit's first
parent, not by every file the push carries (`tools/ci/ci_plan.sh`; the ignore
list is `tools/ci/paths_ignore.txt`). The human decided this: it keeps the
trigger to one commit, and it makes a doc-only tip cost one minute (`plan`)
instead of a subset run.

The trade-off, stated plainly: a push whose earlier commits change code but
whose last commit is docs-only selects no job (`mode=docs-only`), so those code commits get
no push subset from that push. A pull request for the branch still runs the
full matrix on the tip. Without one, the code is covered only by its own push,
if it had one. Revisit this if a branch regularly lands code under a docs-only
final commit with no pull request: the fix is to read the whole push
(`github.event.before` to `github.sha`) in `ci_plan.sh`. The cases are pinned
by `gmake test-ci-plan`.

### Weekly-if-changed while private; nightly-if-changed once public

**Now (private repository): `0 4 * * 1` — weekly, Monday 04:00 UTC, and only
when `main` moved since the last successful scheduled run.**

The arithmetic forces it. A *warm* full matrix is ~220 billable minutes at the
caching task's estimate. A daily scheduled run that never skipped is
~6,600 minutes a month against a 2,000-minute allowance; even at a 30% skip
rate it is ~4,600. Weekly is ~950 in the worst case (every Monday moved) and
0 in the common case (`main` unchanged), which leaves room for the pull
request matrices that are the actual gate.

The cost of that choice is stated plainly: **a change merged to `main` is
matrix-tested by the schedule within at most 7 days**, not the same night.
Earlier coverage is available on demand — open a pull request (the matrix runs
there) or *Actions → CI → Run workflow* with `full=true`. What the gap delays is
the slow, drift-shaped gate only: e2e, format/.pot drift,
traceability, coverage. The push subset (static gates, crate build, AUnit,
SPARK flow) still runs on every push to `main`.

**When the repository goes public: switch to nightly-if-changed** — same skip
logic, one line:

```yaml
  schedule:
    - cron: '0 4 * * *'
```

Why the condition: a public repository gets pull requests from people this
project has no working relationship with, and those PR matrices are the gate —
they cannot wait a week. Hosted minutes are also free for public repositories,
so the quota arithmetic that forces weekly here disappears. Keep the
"only when `main` moved" check in either case: it is what keeps a quiet week
from paying for a matrix that would change nothing.

## What `paths-ignore` may and may not hide

The ignore list is only safe for files no gate reads. It is
`tools/ci/paths_ignore.txt` (read by `ci_plan.sh` for a push), and the same
paths stand under `pull_request.paths-ignore` in `ci.yml`; `gmake test-ci-plan`
fails when the two differ. The list is:

```
docs/adr/**
docs/guide/**
docs/tech-specs/**
docs/architecture/**
docs/contributing/**
docs/plans/**
docs/toolchain/**
docs/features.md
docs/improvement-backlog.md
docs/known-issues.md
CHANGELOG.md
NOTICE.md
STATUS.md
README.md
CONTRIBUTING.md
```

Deliberately **not** ignored, because a gate reads them:

| Path | Read by |
|---|---|
| `docs/requirements/**` | `make validate-reqs` (`migration-check` parses every `.sdoc`) |
| `docs/requirements-migration-map.md`, `…preamble.md` | `requirements` job: `git diff --exit-code` after re-rendering the map |
| `requirements/**` (all of it, including `conops.md`, `README.md`) | `validate-reqs`, `trace-check`, `report` |
| `engine/workflow/tasks/*.md`, `workflow/README.md`, `.claude/**`, `.codex/**`, `.opencode/**` | `make check-workflow` |
| `libs/*/examples/*/tests/*.md` | `make e2e` (bbt scenarios) |
| `libs/docgen/tests/e2e/*.md` | the docgen e2e scenario |
| `libs/*/tests/AGENTS.md` | nothing — but they live inside directories a build touches, and the ignore list stays explicit |

When a new gate starts reading a Markdown file, that file must not be listed in
either copy (`tools/ci/paths_ignore.txt` and the `pull_request` list in `ci.yml`),
and both copies change in the same commit. The lists name paths, not a pattern
for "all Markdown".

## Runners

`runs-on` is routed by one repository variable, so the default (unset) is
GitHub-hosted runners and nothing changes:

```yaml
runs-on: ${{ github.event_name == 'pull_request' && 'ubuntu-latest' || fromJSON(vars.ACLIDA_RUNNER_LABELS || '["ubuntu-latest"]') }}
```

- `ACLIDA_RUNNER_LABELS` unset → `["ubuntu-latest"]`.
- set to `["self-hosted","linux","arm64","aclida"]` → the local runner (see
  [Run the CI Workflow on a Self-Hosted Runner](../how-to/self-hosted-runner.md)).
- **every** pull request — same repository or fork — gets `ubuntu-latest`. A
  `pull_request` event runs a branch's code that has not been reviewed or
  merged, and a self-hosted runner on a developer machine is not where
  unreviewed code should execute. The `plan` job is hosted for the same
  reason: it runs before any routing decision exists.
- the expression is repeated per job rather than read from a `plan` output:
  GitHub accepts `needs.plan.outputs.labels` in `runs-on`, but act 0.2.89
  cannot evaluate a `fromJSON` of a needs output there (`Error while
  evaluating runs-on: Invalid JSON`), which would make the job graph
  unvalidatable locally. One grep finds every copy; `plan` prints the resolved
  labels in its summary, so a wrong variable shows up before the first job
  starts.

**Before the repository becomes public, unset the variable and remove the
runner.** A public repository accepts pull requests from anyone; the routing
keeps them hosted, but the safe state is no self-hosted runner at all. The
teardown is in the [self-hosted runner guide](../how-to/self-hosted-runner.md).

## arm64 (the self-hosted runner's architecture)

Measured under act (`--arch linux/arm64`) on the catthehacker Ubuntu 24.04
arm64 image, running the real jobs from this workflow:

| Tool | aarch64-linux | Evidence |
|---|---|---|
| `alr` 2.1.1 | yes | `setup-alire` downloads `alr-2.1.1-bin-aarch64-linux.zip` |
| `gnat_native=15.1.2` | yes | Alire index has an `aarch64` binary origin (GNAT 15.1.0 build). Historical measurement: CI now selects 16.1.0 for the libraries, 15.2.1 for the formatter / i18n and 15.1.2 for the tracer; the arm64 binary for 16.1.0 is not re-measured |
| `gprbuild` (26.0.1) | yes | installed by the toolchain selection |
| `gnatcov` 26.2.1 | yes | `alr install gnatcov` deploys `gnatcov-aarch64-linux` |
| `gnatprove` 16.1.0 | yes | binary origin `gnatprove-aarch64-linux` |
| `bbt` 0.3.0 | yes | builds from source (Ada only, links with `alr` in ~1 min) |
| `gnatformat` 26.0.0 | yes, slowly | no binary: compiles AdaSAT, gnatcoll, Libadalang, Langkit and GPR2 from source (~9 min of the install step, before any cache) |

Both measured jobs pass on arm64: `build-crates` in 663 s and `unit-tests` in
329 s (native arm64, warm act cache, cold per-crate build trees), against
858 s for the whole five-job push subset on emulated amd64. Every job can run
on the arm64 runner. The job to watch is `e2e`: bbt spawns the example
binaries and compares terminal output, and the `TERM=xterm-256color` variant
asserts escape sequences that a different terminfo/`termicap` matrix can render
differently. Keep `e2e` on a hosted x86_64 runner (a job-level `runs-on:
ubuntu-latest` override) if the arm64 run ever disagrees with it.

## Selecting a subset by hand

*Actions → CI → Run workflow*:

| `full` | `only` | Runs |
|---|---|---|
| `true` (default) | empty | the full matrix |
| `false` | empty | the push subset |
| `true` | `report` | `report` and its dependencies (`text-io-gates`, `build-crates`) |
| `false` | `unit-tests` | the subset, restricted to `unit-tests` and its dependencies |

`only` accepts comma- or space-separated job ids; an unknown id fails the
`plan` job before anything else starts. Locally, `gmake ci-local-plan` prints
the same decision for each event without a container.
