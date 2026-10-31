#!/usr/bin/env bash
# runner.sh — run an EPHEMERAL GitHub Actions runner in a Linux ARM64 container.
#
# One registration serves exactly one job: the runner starts, takes one job,
# deregisters (--ephemeral) and the container exits. This driver restarts it so
# the queue keeps draining, and owns the container's whole lifetime — nothing
# here is a GitHub service, and nothing is registered or started implicitly.
#
# Usage:
#   tools/ci/self-hosted/runner.sh build            # build the image
#   tools/ci/self-hosted/runner.sh start            # foreground loop (Ctrl-C stops)
#   tools/ci/self-hosted/runner.sh stop             # stop the loop and the container
#   tools/ci/self-hosted/runner.sh status           # container state and recent log
#   tools/ci/self-hosted/runner.sh remove [--volumes]
#                                                   # delete the container, the
#                                                   # image and (with --volumes)
#                                                   # the warm caches
#
# Environment:
#   RUNNER_TOKEN    (start) REQUIRED. A repository registration token. The
#                   HUMAN obtains it (see the how-to); it is passed to one
#                   container through the environment and never written to a
#                   file. Valid ~1 hour: a loop that exhausts it stops with a
#                   message asking for a new one.
#   RUNNER_URL      registration endpoint (default this repository)
#   RUNNER_LABELS   labels to advertise (default self-hosted,linux,arm64,aclida)
#   ACLIDA_DOCKER_CONTEXT  docker context (default orbstack)
#   ACLIDA_RUNNER_CPUS / ACLIDA_RUNNER_MEMORY  override the compose limits
#
# Exit codes: 0 success; 1 the runner or a build failed; 2 invalid invocation.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTEXT="${ACLIDA_DOCKER_CONTEXT:-orbstack}"
STATE="${TMPDIR:-/tmp}/aclida-ci-runner"
STOP_FILE="$STATE/stop"
PID_FILE="$STATE/pid"
LOG="$STATE/runner.log"

COMPOSE=(docker --context "$CONTEXT" compose --project-directory "$HERE" -f "$HERE/compose.yaml")

usage () { sed -n '2,31p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

die () { echo "runner: $*" >&2; exit 2; }

compose_available () {
   command -v docker >/dev/null 2>&1 || die "docker not found"
   docker --context "$CONTEXT" info >/dev/null 2>&1 \
      || die "docker context '$CONTEXT' is not reachable (start OrbStack, or set ACLIDA_DOCKER_CONTEXT)"
}

running_pid () {
   [ -f "$PID_FILE" ] || return 1
   local pid; pid="$(cat "$PID_FILE" 2>/dev/null || true)"
   [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null || return 1
   printf '%s\n' "$pid"
}

cmd_build () {
   compose_available
   ( cd "$HERE" && "${COMPOSE[@]}" build )
}

cmd_start () {
   compose_available
   if [ -z "${RUNNER_TOKEN:-}" ]; then
      die "RUNNER_TOKEN is not set: get a registration token first (see docs/guide/how-to/self-hosted-runner.md)"
   fi

   if pid="$(running_pid)"; then
      echo "runner: already running (pid $pid); 'stop' it first" >&2
      return 2
   fi

   mkdir -p "$STATE"
   rm -f "$STOP_FILE"
   export RUNNER_URL="${RUNNER_URL:-https://github.com/adarium-labs/aclida}"
   export RUNNER_LABELS="${RUNNER_LABELS:-self-hosted,linux,arm64,aclida}"

   # The loop is a background subshell so this command owns the terminal and
   # the trap can stop it cleanly.
   (
      trap 'touch "$STOP_FILE"' INT TERM
      : > "$LOG"
      while [ ! -f "$STOP_FILE" ]; do
         echo "=== $(date '+%F %T') starting an ephemeral runner (labels: $RUNNER_LABELS)"
         rc=0
         "${COMPOSE[@]}" up --abort-on-container-exit --exit-code-from runner >>"$LOG" 2>&1 || rc=$?
         "${COMPOSE[@]}" down --remove-orphans >>"$LOG" 2>&1 || true
         if [ -f "$STOP_FILE" ]; then break; fi
         if [ "$rc" -eq 2 ]; then
            echo "=== registration failed (expired or refused token) — see $LOG" >>"$LOG"
            exit 2
         fi
         echo "=== $(date '+%F %T') job finished (rc=$rc); registering the next ephemeral runner"
         sleep 2
      done
   ) &
   echo $! > "$PID_FILE"

   echo "runner: loop pid $(cat "$PID_FILE"); log $LOG"
   echo "runner: it registers ONE job at a time; Ctrl-C or 'runner.sh stop' stops it"
   # Foreground: follow the log so the operator sees what happens.
   tail -f "$LOG" &
   tail_pid=$!
   trap 'kill "$tail_pid" 2>/dev/null || true' EXIT
   while pid="$(running_pid)"; do
      sleep 2
   done || true
   kill "$tail_pid" 2>/dev/null || true
   echo "runner: stopped"
}

cmd_stop () {
   mkdir -p "$STATE"
   touch "$STOP_FILE"
   if pid="$(running_pid)"; then
      kill "$pid" 2>/dev/null || true
      for _ in $(seq 1 30); do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
   fi
   rm -f "$PID_FILE"
   docker --context "$CONTEXT" compose --project-directory "$HERE" -f "$HERE/compose.yaml" down --remove-orphans >/dev/null 2>&1 || true
   echo "runner: stopped (container removed; warm-cache volumes kept)"
}

cmd_status () {
   compose_available
   echo "docker context: $CONTEXT"
   if pid="$(running_pid)"; then echo "loop: running (pid $pid)"; else echo "loop: not running"; fi
   "${COMPOSE[@]}" ps || true
   if [ -s "$LOG" ]; then
      echo "--- last 20 log lines ($LOG)"
      tail -n 20 "$LOG"
   fi
}

cmd_remove () {
   local volumes=0
   [ "${1:-}" = "--volumes" ] && volumes=1
   cmd_stop >/dev/null 2>&1 || true
   "${COMPOSE[@]}" down --remove-orphans --rmi local >/dev/null 2>&1 || true
   if (( volumes == 1 )); then
      "${COMPOSE[@]}" down --volumes >/dev/null 2>&1 || true
   fi
   rm -rf "$STATE"
   echo "runner: container and image removed$([ "$volumes" -eq 1 ] && echo ' (warm caches deleted)')"
   echo "runner: the GitHub-side registration is removed by --ephemeral when its job ends;"
   echo "        delete any leftover entry under Settings > Actions > Runners."
}

case "${1:-}" in
   build)  shift; cmd_build "$@" ;;
   start)  shift; cmd_start "$@" ;;
   stop)   shift; cmd_stop "$@" ;;
   status) shift; cmd_status "$@" ;;
   remove) shift; cmd_remove "$@" ;;
   -h|--help|help) usage ;;
   "")     usage; exit 2 ;;
   *)      echo "runner: unknown command: $1" >&2; usage >&2; exit 2 ;;
esac
