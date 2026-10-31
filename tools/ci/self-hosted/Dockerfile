# Ephemeral GitHub Actions runner for the Aclida CI workflow.
#
# linux/arm64 only: it is built for OrbStack on an Apple Silicon Mac and the
# only platform this runner is meant to serve. The image carries the tools the
# workflow installs or expects on a hosted ubuntu-latest runner, so a step that
# works on GitHub does not fail here for a missing package:
#
#   * the runner itself (pinned; the version is verified against the release's
#     published sha256 before it is unpacked),
#   * git, curl, jq, unzip, xz — actions and the workflow scripts,
#   * GNU make 4, python3 + venv, uv — the Makefile spine and engine steps,
#   * build-essential, libgmp-dev, libgnutls28-dev, unixodbc-dev — the GNAT
#     toolchain and Libadalang builds (the workflow's `sudo apt-get install
#     libgmp-dev` steps are then a no-op),
#   * sudo for the `ubuntu`-style steps the workflow runs verbatim.
#
# See docs/guide/how-to/self-hosted-runner.md for the security model and for
# the setup steps a human must perform.
FROM ubuntu:24.04

ARG RUNNER_VERSION=2.338.2
# Release asset digest, from the actions/runner release notes.
ARG RUNNER_SHA256=670adb2f268fe21dcbb58b3db0e0aa9d5b3bddfe2c651481336e561ff86de945

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      build-essential \
      ca-certificates \
      curl \
      git \
      jq \
      libgmp-dev \
      libgnutls28-dev \
      libicu-dev \
      make \
      python3 \
      python3-pip \
      python3-venv \
      sudo \
      tzdata \
      unixodbc-dev \
      unzip \
      xz-utils \
 && rm -rf /var/lib/apt/lists/*

# A non-root runner with passwordless sudo: the workflow runs steps that call
# `sudo apt-get install` directly. The container is disposable and only runs
# commits already merged or pushed to this repository (see the fork guard in
# .github/workflows/ci.yml), so root-in-container buys nothing.
RUN userdel -r ubuntu 2>/dev/null || true \
 && useradd --create-home --shell /bin/bash --uid 1000 runner \
 && printf 'runner ALL=(ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/runner \
 && chmod 0440 /etc/sudoers.d/runner

# uv: the Makefile's engine steps use it directly (`uv run --project ...`).
RUN curl -fsSL https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin INSTALLER_NO_MODIFY_PATH=1 sh \
 && uv --version

# The runner.
RUN set -eux; \
    curl -fsSL -o /tmp/runner.tar.gz \
      "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-arm64-${RUNNER_VERSION}.tar.gz"; \
    echo "${RUNNER_SHA256}  /tmp/runner.tar.gz" | sha256sum -c -; \
    mkdir -p /home/runner/actions-runner; \
    tar xzf /tmp/runner.tar.gz -C /home/runner/actions-runner; \
    rm /tmp/runner.tar.gz; \
    cd /home/runner/actions-runner; \
    ./bin/installdependencies.sh; \
    chown -R runner:runner /home/runner/actions-runner

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod 0755 /usr/local/bin/entrypoint.sh

USER runner
WORKDIR /home/runner

# One registration, one job, then exit: `--ephemeral` makes the runner
# deregister itself, and the container is removed by the driver, so no
# registration token and no runner credential outlives the job.
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
