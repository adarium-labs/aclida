# Run CI on a Self-Hosted Runner

The CI workflow runs on GitHub-hosted runners by default. These are billed per
minute against a 2,000-minute monthly allowance on GitHub Free, and one full
matrix costs about 370 of them (see the
[CI pipeline reference](../reference/ci-pipeline.md)). This guide sets up an
*ephemeral* runner in a Linux ARM64 container on the developer's Mac so the
heavy jobs can run there instead, for free, while GitHub-hosted capacity stays
for what only GitHub can do.

## Problem

You want the Aclida CI to run on your own hardware without changing what the
workflow does and without leaving a long-lived credential or a reusable
runner behind.

## What the setup is

| Piece | What it does |
|---|---|
| `tools/ci/self-hosted/Dockerfile` | Ubuntu 24.04 arm64 image: the runner (pinned, verified by sha256), git, make 4, python3, uv, build-essential, libgmp-dev — the tools the workflow's steps use |
| `tools/ci/self-hosted/compose.yaml` | 8 CPU / 10 GB limits, warm named volumes for the Alire and uv caches, `RUNNER_TOKEN` passed through from the environment |
| `tools/ci/self-hosted/entrypoint.sh` | `config.sh --ephemeral` then one `run.sh`: exactly one job per registration |
| `tools/ci/self-hosted/runner.sh` | build / start / stop / status / remove, and the restart loop that re-registers after each job |
| repository variable `ACLIDA_RUNNER_LABELS` | the routing switch the workflow reads; unset = GitHub-hosted |

The container is the trust boundary: the job runs as `runner` inside it with
passwordless sudo, so a compromised step can do anything *inside the
container*, and nothing on the Mac outside the named volumes.

## Prerequisites

- **OrbStack** running (Docker context `orbstack`). Another context works via
  `ACLIDA_DOCKER_CONTEXT`.
- **`gh`** authenticated to the repository, for the registration token.
- An Apple Silicon Mac with at least 12 GB free; the limits assume ~16 GB.

## Steps

### 1. Decide that you want this

Only do this while the repository is **private**. Read "Security" below before
you start; the last step of the teardown is mandatory before the repository
goes public.

### 2. Build the image

```bash
tools/ci/self-hosted/runner.sh build
```

The first build downloads ~150 MB (runner) plus the apt and uv installs.

### 3. Get a registration token (the human step)

Tokens are short-lived (~1 hour) and minted per registration. The human runs:

```bash
gh api -X POST repos/adarium-labs/aclida/actions/runners/registration-token --jq .token
```

Nothing in this repository stores that token: `runner.sh` passes it in the
environment of one container, `entrypoint.sh` uses it for `config.sh` and
never writes it to disk, and the runner credential `config.sh` derives is
invalidated when the ephemeral job ends.

### 4. Start the runner

```bash
RUNNER_TOKEN="$(gh api -X POST repos/adarium-labs/aclida/actions/runners/registration-token --jq .token)" \
  tools/ci/self-hosted/runner.sh start
```

The command stays in the foreground and tails the runner log. One container
serves one job, the driver re-registers for the next one, and the loop runs
until you stop it. `Ctrl-C` stops it (the container is removed, the warm-cache
volumes are kept).

A token expires after ~1 hour; when the loop hits an expired token it stops
with `registration failed (expired or refused token)` in the log. That is
expected after an idle hour — start it again with a fresh token.

### 5. Route the workflow to it

Set the repository variable once:

```bash
gh variable set ACLIDA_RUNNER_LABELS \
  --body '["self-hosted","linux","arm64","aclida"]' \
  --repo adarium-labs/aclida
```

Every push, scheduled and manual run now asks for those labels. Pull requests —
from forks and from this repository alike — still get `ubuntu-latest`: the
workflow's `runs-on` sends every `pull_request` event to GitHub-hosted runners.

Check it took effect: the next run's `plan` step prints the resolved labels,
and the job shows `self-hosted, linux, arm64, aclida` under its runner name.

### 6. Stop, and remove

```bash
tools/ci/self-hosted/runner.sh stop                # stop the loop and the container
tools/ci/self-hosted/runner.sh remove              # also delete the image
tools/ci/self-hosted/runner.sh remove --volumes    # also delete the warm caches
```

Then, in Settings → Actions → Runners, delete any entry left behind by a
container killed mid-job (`--ephemeral` deregisters a runner whose job ends
normally; a `kill -9` leaves the entry until GitHub prunes it).

## Security

- **Never run a self-hosted runner on a public repository.** A public fork can
  open a pull request and its code would execute on your machine. The workflow
  routes fork pull requests to `ubuntu-latest`, but that guard is one line of
  YAML; the safe state is no runner at all.
- **Before going public**: unset the variable and remove the runner.

  ```bash
  gh variable delete ACLIDA_RUNNER_LABELS --repo adarium-labs/aclida
  tools/ci/self-hosted/runner.sh remove --volumes
  ```

  Verify: Settings → Actions → Runners lists nothing, and Settings → Secrets
  and variables → Variables has no `ACLIDA_RUNNER_LABELS`.
- **The token is per registration.** It is never committed, never written to a
  file by this tooling, and it is useless once its job ends. Do not paste it
  into a shell history you share, and prefer the `$(…)` form above over
  `export`.
- **The container holds nothing valuable.** Only four named Docker volumes
  (Alire data/config/cache, uv cache, the work directory) survive it. The work
  directory is a checkout of this repository, not a copy of your home.
- **Do not mount the Docker socket or your home directory** into the runner
  container. The compose file mounts neither.
- **Actions still run.** `actions/checkout@v4` and friends are fetched from
  GitHub at job time, exactly as on a hosted runner; a self-hosted runner does
  not make the workflow hermetic.

## Troubleshooting

**`docker context 'orbstack' is not reachable`** — OrbStack is not running, or
the docker CLI is not on `PATH`.

**`registration failed`** — the token expired (>1 h) or was already used. Mint
a new one.

**`Skipping unsupported platform -- Try running with -P …`** in `act`, not
here: that is `act`, which needs `-P self-hosted=…` to map the label to an
image. It does not affect GitHub.

**A job is starved** — raise `deploy.resources.limits` in `compose.yaml`;
`backend-gates` (five backends) and `report` (gnatcov) are the heaviest. The
host has 18 CPUs and ~16 GB in total; leave it at least 4 CPUs.

**Caches are cold after a rebuild** — the volumes are keyed by project name
(`aclida-ci-runner`), so `build` and `remove` (without `--volumes`) keep them.
`remove --volumes` deletes them deliberately.
