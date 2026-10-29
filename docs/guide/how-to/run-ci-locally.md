# Run the CI Workflow Locally (`act`)

The GitHub Actions workflow (`.github/workflows/ci.yml`) is the release gate:
requirements, every crate build, every AUnit suite, the five string backends,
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
- **The runner image**: `docker pull --platform linux/amd64 \
  catthehacker/ubuntu:act-24.04` (see "Why amd64" below).
- **GNU make 4+** on the host: `brew install make`. The workflow's steps call
  bare `make`, which inside the Ubuntu 24.04 container is GNU make 4.3 — but a
  host-side `gmake` is still what you reproduce failures with.

## Steps

### 1. Run one job

```bash
tools/ci/run-local.sh text-io-gates        # cheapest first
tools/ci/run-local.sh requirements
tools/ci/run-local.sh build-crates
```

The script logs to `/tmp/act-logs/<job>.log` and prints the tail of the log on
failure. `--list` shows the job ids; `all` runs every job act can model, in
cost order, stopping at the first failure (`--continue` to keep going).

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
| Copy, not bind | `act` default (no `--bind`) | `tools/ci/checkout-siblings.sh` creates `.ci-siblings` and `ln -sfn` links into the checkout's parent; Alire writes `~/.local/share/alire` and per-crate `obj/`/`lib/`. All of it stays in the container. |
| Image | `catthehacker/ubuntu:act-24.04` | The `full-*` image preinstalls a large tool set; this workflow installs what it needs (Alire, uv, gnatcov, gnatformat, bbt), so the small image matches the runner more closely. |
| Architecture | `--container-architecture linux/amd64` | GitHub's `ubuntu-latest` is x86_64 and Alire publishes `gnat_native` binaries for x86_64-linux and (15.1.2+) aarch64-linux. Forcing amd64 matches the runner; it is emulated on Apple Silicon (about 3-5x slower than native, most visible in the GNAT compiles). |
| Caches | `--cache-server-path /tmp/act-cache` | `actions/cache` works within one `act` run but does not persist the way a GitHub cache does. Never treat a cache hit here as evidence about GitHub's cache keys. |
| Artifacts | `--artifact-server-path /tmp/act-artifacts` | `actions/upload-artifact` needs a server; the files land there instead of on GitHub. |
| Secrets | none | The workflow uses no secrets and declares `permissions: contents: read`. |

Configuration lives in `.actrc` (image, architecture), which `act` reads from
the directory the script runs it in. The script also takes a machine-wide
`mkdir` lock (`/tmp/act-run.lock`): act names containers after the workflow
and job and binds its artifact/cache servers on fixed ports, so two
invocations collide even with separate staging directories.

## Act versus GitHub

Validated locally by `tools/ci/run-local.sh all`; "GitHub-only" items cannot be
proven here and are the residual risk of the first real push.

| Area | Under `act` | Only a real runner proves |
|---|---|---|
| YAML schema, job graph, needs/stages | yes (`act -l`, real run) | — |
| `run:` steps, gate scripts, builds, tests | yes, in Ubuntu 24.04 | exact runner image patch level |
| `alire-project/setup-alire@v4` (composite) | yes, composite steps run | its `actions/cache` restore and the `runner.arch` it sees |
| `astral-sh/setup-uv@v6`, `actions/checkout@v4` | yes | — |
| `actions/cache@v4` key/restore semantics | partial (in-memory cache server) | cache-hit behaviour, key stability across runs, eviction |
| Concurrency group, `cancel-in-progress` | no (no queue) | push races |
| `permissions: contents: read` | not enforced | a step needing a token scope |
| Artifact upload (report, flow output) | writes to `/tmp/act-artifacts` | the upload API and retention |
| Matrix `fail-fast: false` | one variant per invocation (`--matrix term:dumb`); `all` runs the real fan-out | — |
| Job concurrency | `all` runs one job at a time: eight parallel emulated GNAT builds exhausted the host (`gnat1: Killed signal terminated program`) | the runner fleet's parallelism |
| GitHub-hosted runner CPU/disk/network | local machine, emulated amd64, one job at a time (`all` passes `--concurrent-jobs 1`) | timeouts, download flakiness, the real per-job parallelism |
| macOS/Windows runners | not modelled | n/a (the workflow is linux-only today) |

## Jobs validated locally (2026-10-28)

All eleven jobs were run under act 0.2.89 on the 24.04 image, amd64
(emulated). Times are wall-clock on an Apple M5 Max and include the cold
toolchain/index downloads a warm GitHub cache would serve.

| Job | Result | Time | Notes |
|---|---|---|---|
| `text-io-gates` | pass | 5 s | — |
| `requirements` | pass | 91 s | needed the engine-tools fix (`uv run --project` kept the root as cwd) |
| `build-crates` | pass | 840 s | needed the alr 2.1.1 + GNAT 15.1.2 pin |
| `unit-tests` | **fail** | 165 s | red at `libs/common/tests`: the `Long_Long_Float` `Storage_Error` below, now visible thanks to the exit-status wiring |
| `backend-gates` | **fail** | — | the same defect: the `standard` suite exits 1 |
| `e2e` | pass | 3840 s (`dumb`), 3420 s (`xterm-256color`) | both matrix variants; needed the CI-marker fix in `tools/run_e2e.sh` |
| `format-check` | pass | 2744 s | — |
| `pot-check` | pass | 2581 s | needed the generated-config fix in `regen_pot.sh` |
| `trace-check` | pass | 824 s | builds the Libadalang tracer |
| `report` | **fail** | — | `coverage-test` stops at `libs/common/tests` on the same defect; the exemption is gone and the env placeholders are covered |
| `prove-flow` | pass | 2193 s | needed the generated-config fix in `tools/prove.sh` and the loopback artifact server |

Those three red rows are one defect, and the honest result: the workflow was
green only because the AUnit mains threw their status away. The coverage job
stops at the first covered crate (`libs/common/tests`) once its suite exits
non-zero.

## Earlier `Long_Long_Float` failure on x86_64

`unit-tests` and `backend-gates` are **red** on linux/x86_64 because
`libs/common/tests` raises a `Storage_Error`; the AUnit-status wiring (issue
P0) makes that visible instead of a green job.

```
ERROR Floating-Point Range and Precision : Test Big_Real Correctly Rounded
    STORAGE_ERROR
    Exception Message: Ada.Numerics.Big_Numbers.Big_Integers.Bignums.Normalize: big integer limit exceeded
    ... Aclida.Conversion.Convert_To_Long_Long_Float.Target_Conversions.To_Big_Real
        at a-nbnbre.adb:159
    ... Aclida.Conversion.Convert_To_Long_Long_Float.Convert_Exact
        at aclida-conversion.adb:160
Total Tests Run:   90
Successful Tests:  89
Failed Assertions: 0
Unexpected Errors: 1
```

Cause. On x86_64 `Long_Long_Float` is 80-bit extended (`Machine_Mantissa` =
64, `'Last` = 1.19e4932). `Convert_Exact` (`libs/common/src/aclida-conversion.adb`)
range-checks a `Big_Real` against `Target'First .. Target'Last` by converting
both bounds to `Big_Real`; `Float_Conversions.To_Big_Real (Long_Long_Float'Last)`
raises `STORAGE_ERROR` (GNAT's bignum holds ~2**7900, the bound needs
~2**16384). GNAT's own `From_Big_Real` has the same bound conversion in its
precondition, so catching the first failure only moves it. Small values are
unaffected (`From_Big_Real (4)` returns 4.0); every `Big_Real` input to
`To_Long_Long_Float` dies on x86_64 only. Reproduced standalone with
`gnatmake -gnat2022` against the pinned GNAT 15.1.2 toolchain.

The conversion now rounds the exact rational with `Big_Integer` arithmetic
instead of GNAT's floating conversion generic. The follow-up
[coverage audit](../../plans/2026-10-29-conversion-coverage-audit.md) records
the boundary tests, the corrected subnormal grid, the removed redundant
decisions and the platform differences. The full x86_64 coverage result is
14 non-exempted conversion violations, within the unchanged baseline of 15;
native arm64 has 15. Both unrestricted coverage gates pass.

## Troubleshooting

**Fresh client reports `aclida.ads` / `string_types.ads` not found:** check
whether `alr with` actually added the dependency. On Linux, solving the
transitive `simple_components` system dependencies (`libgnutls`, `unixodbc`)
can time out with an incomplete solution. `alr -n with` then answers its
confirmation with **No**, prints `No changes applied`, and returns zero.
The resulting client has no dependencies: `alr show --solve` lists only
`client`, and `alr printenv` sets `GPR_PROJECT_PATH` to the client directory
alone. `gprls -v -P client.gpr` consequently lists only client and runtime
sources. Both missing units belong to `libs/common/src`, imported through
`aclida_style.gpr`; the relative source directory is not the cause.

This is a real probe setup defect, also possible on GitHub's Linux runners.
`tools/check_client_no_ada2022.sh` uses `alr -f with` to accept the proposed
solution, checks that the dependency was recorded, then requires the client
to build and run. Missing dependencies actually needed by the client still
fail that build. Build failures now print the solution and environment.

- `image found but platform does not match` — the local image is arm64 but
  `.actrc` asks for amd64. `docker pull --platform linux/amd64
  catthehacker/ubuntu:act-24.04`.
- `fatal: not a git repository` in a `run:` step — act ran from the live
  worktree instead of the staged snapshot; run through
  `tools/ci/run-local.sh`, not `act` directly.
- A step that works on GitHub but not here: check the table above before
  touching `ci.yml`; report it as an act artefact.
