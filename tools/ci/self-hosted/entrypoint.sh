#!/usr/bin/env bash
# entrypoint.sh — register once, run exactly one job, deregister, exit.
#
# Runs inside the runner container (see Dockerfile). The registration token
# arrives in the environment, is used for `config.sh`, and is never written to
# a file: `config.sh` derives its own short-lived credential, and `--ephemeral`
# invalidates it when the job ends. The container is removed after that.
#
# Environment:
#   RUNNER_TOKEN   (required) registration token for RUNNER_URL
#   RUNNER_URL     (required) e.g. https://github.com/adarium-labs/aclida
#   RUNNER_NAME    (optional) runner name; defaults to a unique local name
#   RUNNER_LABELS  (optional) extra labels, comma-separated (default: aclida)
#
# Exit codes: 0 the job ran (whatever its result — the result is reported to
# GitHub); 2 configuration failed (bad or expired token, unreachable URL).
set -euo pipefail

: "${RUNNER_URL:?RUNNER_URL is not set}"
: "${RUNNER_TOKEN:?RUNNER_TOKEN is not set}"
RUNNER_NAME="${RUNNER_NAME:-aclida-arm64-$(hostname)-$$}"
RUNNER_LABELS="${RUNNER_LABELS:-aclida}"

cd /home/runner/actions-runner

# --replace: a stale registration with the same name (a container killed mid
#   job) must not block the next one.
# --disableupdate: the image pins the version; upgrading means rebuilding the
#   image (or the runner would rewrite its own binaries and the pin would lie).
./config.sh \
   --unattended \
   --ephemeral \
   --replace \
   --disableupdate \
   --url "$RUNNER_URL" \
   --token "$RUNNER_TOKEN" \
   --name "$RUNNER_NAME" \
   --labels "$RUNNER_LABELS" \
   --work /home/runner/_work

# unset so the credential handed to a child process cannot leak it
unset RUNNER_TOKEN

exec ./run.sh
