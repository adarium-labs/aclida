#!/usr/bin/env bash
# run-local.sh
# Run .github/workflows/ci.yml locally under `act`, one job at a time, so a
# workflow change is validated before it reaches a GitHub runner (FG-8).
#
# Why this exists: the workflow has never run on GitHub, and debugging it by
# pushing is a 20-minute round trip per fix. `act` runs the same YAML in the
# same kind of container, so a failure here is a failure there — except for
# the items listed in docs/guide/how-to/run-ci-locally.md ("Act versus GitHub").
#
# Usage:
#   tools/ci/run-local.sh --list                 # job ids and stages, no run
#   tools/ci/run-local.sh text-io-gates          # one job
#   tools/ci/run-local.sh text-io-gates requirements ...
#   tools/ci/run-local.sh all                    # every job the chosen event runs
#   tools/ci/run-local.sh e2e --matrix term:dumb
#   tools/ci/run-local.sh --keep text-io-gates   # keep the container (debugging)
#   tools/ci/run-local.sh --arch linux/arm64 requirements
#   tools/ci/run-local.sh --event workflow_dispatch --input full=true all
#   tools/ci/run-local.sh push-all               # the push subset, in one run
#
#   Extra arguments after `--` go to `act` verbatim.
#
# Events (--event, default push): the workflow's own trigger policy decides
# which jobs run, so the event is part of the fixture. `push` runs the push
# subset; `pull_request` and `--event workflow_dispatch --input full=true` run
# the full matrix; `--input full=false` runs the subset. `schedule` needs a
# payload and a token (see docs/guide/reference/ci-pipeline.md) and is dry-run
# only here. `push-all` is the shortcut for the push subset in ONE act run.
#
# Behaviour:
#   * every job runs against a STAGED snapshot (default /tmp/act-src): the
#     working tree's committed + untracked-unignored files are tar-copied into
#     a fresh directory that gets its own `git init` + commit. Needed because
#     `git diff --exit-code` steps cannot work on a git WORKTREE, whose `.git` is
#     a file pointing at a host path that does not exist in the container.
#     The snapshot is one commit of the current tree, so a step that rewrites a
#     tracked file still shows as `git diff` drift, exactly as on a runner;
#   * one act invocation per named job (which also runs that job's `needs`),
#     so a failure names the job and its log; `all` is ONE invocation of the
#     whole workflow, so the job graph behaves as it does on a runner (one
#     job at a time: parallel emulated GNAT builds exhaust the host);
#   * logs: /tmp/act-logs/<job>[-<variant>].log (full act output), the exit
#     status of every job is summarised at the end;
#   * COPY mode (act's default, never --bind): the workflow's side effects
#     (siblings, Alire state, build trees) stay inside the container;
#   * named jobs run in the order given and stop at the first failure — pass
#     --continue to keep going; `all` ignores --continue (act's own
#     `fail-fast` and the needs graph decide what still runs).
#
# Environment:
#   ACT          act binary (default: act from PATH)
#   ACT_IMAGE    runner image override (default: .actrc)
#   ACT_ARCH     container architecture (default: linux/amd64, .actrc)
#   ACT_STAGE    staging directory (default: /tmp/act-src)
#   ACT_LOCK     lock directory, one run at a time (default: /tmp/act-run.lock)
#   ACT_LOCK_WAIT seconds to wait for a live lock before giving up (default 900)
#   ACT_ARTIFACT_ADDR address act's artifact server binds (default 127.0.0.1)
#   ACT_CACHE_ADDR   address act's cache server binds (default 127.0.0.1)
#   ACT_LOG_DIR  log directory (default: /tmp/act-logs)
#
# Exit codes: 0 every requested job passed; 1 at least one job failed;
# 2 invalid invocation or act missing.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_DIR="${ACT_LOG_DIR:-/tmp/act-logs}"
STAGE="${ACT_STAGE-/tmp/act-src}"
ACT="${ACT:-act}"
ACT_IMAGE="${ACT_IMAGE:-}"
ACT_ARCH="${ACT_ARCH:-}"

# validate_stage: refuse an ACT_STAGE the driver may not `rm -rf`
# The stage directory is deleted and re-created on every run, so an override
# must be a throwaway path: non-empty, inside ${TMPDIR:-/tmp}, and never the
# filesystem root, $HOME, the repo root or an ancestor of either (a typo in
# ACT_STAGE would otherwise wipe real data).
validate_stage () {
   local raw="$1" tmp resolved root_resolved home_resolved
   [ -n "$raw" ] || { echo "run-local: ACT_STAGE must not be empty" >&2; return 1; }
   case "$raw" in
      /*) : ;;
      *)  echo "run-local: ACT_STAGE must be an absolute path (got '$raw')" >&2; return 1 ;;
   esac
   # The temp roots an override may live under: $TMPDIR (macOS sets it to a
   # per-user /var/folders path) and /tmp, which is where the default lives.
   local allowed=0
   tmp="$(cd "${TMPDIR:-/tmp}" 2>/dev/null && pwd -P)" || tmp=""
   local dev_tmp
   dev_tmp="$(cd /tmp 2>/dev/null && pwd -P)" || dev_tmp=""
    # Resolve the existing ancestor before creating anything. Python's realpath
    # also resolves symlinks when the final path components do not exist.
    resolved="$(python3 - "$raw" <<'PY'
import os
import sys
print(os.path.realpath(sys.argv[1]))
PY
    )" || {
      echo "run-local: cannot resolve ACT_STAGE '$raw'" >&2; return 1; }
   root_resolved="$(cd "$ROOT" && pwd -P)"
   home_resolved="$(cd "$HOME" 2>/dev/null && pwd -P)"

   [ "$resolved" != "/" ] || { echo "run-local: ACT_STAGE must not be /" >&2; return 1; }
   [ "$resolved" != "$home_resolved" ] || {
      echo "run-local: ACT_STAGE must not be \$HOME ($home_resolved)" >&2; return 1; }
   [ "$resolved" != "$root_resolved" ] || {
      echo "run-local: ACT_STAGE must not be the repo root ($root_resolved)" >&2; return 1; }
   # Refuse any ancestor of the repo root or of $HOME (deleting one destroys them).
   case "$root_resolved/" in
      "$resolved"/*) [ "$resolved" = "/" ] || {
         echo "run-local: ACT_STAGE '$resolved' is an ancestor of the repo root" >&2; return 1; } ;;
   esac
   case "$home_resolved/" in
      "$resolved"/*) { echo "run-local: ACT_STAGE '$resolved' is an ancestor of \$HOME" >&2; return 1; } ;;
   esac
   # And it must live under a temp directory.
   for tmp in "$tmp" "$dev_tmp"; do
      [ -n "$tmp" ] || continue
      case "$resolved/" in
         "$tmp"/*) allowed=1; break ;;
      esac
   done
   (( allowed == 1 )) || {
      echo "run-local: ACT_STAGE must be under a temp directory (${tmp_display:-${TMPDIR:-/tmp}} or /tmp), got '$resolved'" >&2
      return 1; }
    mkdir -p "$resolved" 2>/dev/null || {
       echo "run-local: cannot create ACT_STAGE '$raw'" >&2; return 1; }
    STAGE="$resolved"
}

# stage_snapshot: the working tree as a repository act can copy
# Copying a Paseo/`git worktree` checkout copies a `.git` FILE that names a
# container-unreachable path, so every `git` step would fail (and `.gitignore`
# would not apply). Snapshot the tree instead: every tracked file at its
# WORKING-TREE content (so uncommitted fixes are under test, as they would be
# after a commit) plus the untracked-but-not-ignored ones, then one commit.
# A step that rewrites a tracked file therefore shows up as `git diff` drift.
stage_snapshot () {
   echo "=== staging the working tree in $STAGE"
   rm -rf "$STAGE"
   mkdir -p "$STAGE"
   local list
   list="$(mktemp)"
   git -C "$ROOT" ls-files -z -c -o --exclude-standard | tr '\0' '\n' \
      | while IFS= read -r f; do
           [ -e "$ROOT/$f" ] && printf '%s\0' "$f"
        done > "$list" || { rm -f "$list"; return 1; }
   ( cd "$ROOT" && tar -c --null -T "$list" ) | tar -x -C "$STAGE"
   local rc=$?
   rm -f "$list"
   (( rc == 0 )) || return 1
   git -C "$STAGE" init -q || return 1
   git -C "$STAGE" -c user.name=act -c user.email=act@localhost \
      -c commit.gpgsign=false add -A >/dev/null || return 1
   git -C "$STAGE" -c user.name=act -c user.email=act@localhost \
      -c commit.gpgsign=false commit -q -m "act snapshot: $(git -C "$ROOT" rev-parse --short HEAD) + working tree" \
      >/dev/null || return 1
   echo "    $(git -C "$STAGE" rev-parse --short HEAD) ($(git -C "$STAGE" ls-files | wc -l | tr -d ' ') files)"
   stage_import_origin_main
}

# stage_import_origin_main: copy the source's origin/main, with its FULL history,
# into the staging as refs/remotes/origin/main (the steps `check-spark-mode
# BASE=origin/main` and `test-ci-plan` read it). The snapshot keeps its one root
# commit: HEAD, the index and the captured tree are untouched, and the fetch
# writes no FETCH_HEAD. The staging stays autonomous: its objects are copied
# (no --depth, no alternates, no host path). Nothing falls back to main or
# HEAD: on failure an explicit `run-local: ERROR:` line names the cause, the
# staging of the other jobs goes on, and the step that needs origin/main fails.
stage_import_origin_main () {
   if ! git -C "$ROOT" rev-parse --verify -q 'refs/remotes/origin/main^{commit}' >/dev/null; then
      echo "run-local: ERROR: origin/main is missing in $ROOT (no refs/remotes/origin/main);" \
         "the SPARK_Mode ratchet and test-ci-plan will fail on it" >&2
      return 0
   fi
   if git -C "$STAGE" fetch -q --no-tags --no-write-fetch-head "$ROOT" \
         '+refs/remotes/origin/main:refs/remotes/origin/main'; then
      echo "    origin/main imported: $(git -C "$STAGE" rev-parse --short refs/remotes/origin/main)" \
         "($(git -C "$STAGE" rev-parse refs/remotes/origin/main))"
   else
      echo "run-local: ERROR: cannot import origin/main from $ROOT into the staging (git fetch failed);" \
         "the SPARK_Mode ratchet and test-ci-plan will fail on it" >&2
   fi
   return 0
}

keep=0
continue_on_failure=0
matrix=()
jobs=()
extra=()
event=push
event_inputs=()

usage () { sed -n '2,62p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

all=0
subset=0
while (( $# > 0 )); do
   case "$1" in
      --list)    "$ACT" -l 2>/dev/null | sed -n '/Job ID/,$p'; exit $? ;;
      --keep)    keep=1; shift ;;
      --continue) continue_on_failure=1; shift ;;
      --arch)    ACT_ARCH="$2"; shift 2 ;;
      --image)   ACT_IMAGE="$2"; shift 2 ;;
      --matrix)  matrix+=(--matrix "$2"); shift 2 ;;
      --event)   event="$2"; shift 2 ;;
      --input)   event_inputs+=(--input "$2"); shift 2 ;;
      -h|--help) usage; exit 0 ;;
      --)        shift; extra+=("$@"); break ;;
      all)       all=1; shift ;;
      push-all)  all=1; subset=1; shift ;;
      -*)        echo "run-local: unknown option $1" >&2; usage >&2; exit 2 ;;
      *)         jobs+=("$1"); shift ;;
   esac
done

case "$event" in
   push|pull_request|schedule|workflow_dispatch) ;;
   *) echo "run-local: unknown event '$event' (push|pull_request|schedule|workflow_dispatch)" >&2; exit 2 ;;
esac

command -v "$ACT" >/dev/null 2>&1 || { echo "run-local: $ACT not found (brew install act)" >&2; exit 2; }
(( ${#jobs[@]} > 0 || all == 1 )) || { echo "run-local: no job given" >&2; usage >&2; exit 2; }

mkdir -p "$LOG_DIR"

# act names each container after the workflow and job, and its artifact/cache
# servers bind a fixed port on the act network, so two invocations collide even
# with separate staging dirs (the second fails to remove a volume the first
# still holds). Serialise instead: one run-local.sh at a time, machine-wide.
# ACT_LOCK overrides the lock path; ACT_LOCK_WAIT bounds the wait (seconds).
#
# The lock directory holds `owner`, the PID that took it. A crashed run
# (SIGKILL, a rebooted shell) leaves the directory behind; a waiting run takes
# it over once that PID is gone, instead of blocking forever.
LOCK="${ACT_LOCK:-/tmp/act-run.lock}"
LOCK_WAIT="${ACT_LOCK_WAIT:-900}"

take_lock () {
   mkdir "$LOCK" 2>/dev/null || return 1
   printf '%s\n' "$$" > "$LOCK/owner"
}

lock_owner_alive () {
   local pid
   pid="$(cat "$LOCK/owner" 2>/dev/null || true)"
   [ -n "$pid" ] || return 1
   kill -0 "$pid" 2>/dev/null
}

if ! take_lock; then
   echo "=== waiting for another run-local.sh (lock: $LOCK)"
   waited=0
   while :; do
      if ! lock_owner_alive; then
         # No live owner: either a stale lock, or the owner writes `owner` a
         # moment after mkdir. Only reclaim a lock that has an `owner` file
         # naming a dead PID.
         if [ -f "$LOCK/owner" ]; then
            echo "=== taking over the stale lock left by PID $(cat "$LOCK/owner" 2>/dev/null)"
            rm -rf "$LOCK"
            take_lock && break
         fi
      fi
      if (( waited >= LOCK_WAIT )); then
         echo "run-local: the lock $LOCK is still held after ${LOCK_WAIT}s" >&2
         echo "  owner: $(cat "$LOCK/owner" 2>/dev/null || echo unknown)" >&2
         echo "  remove it by hand only when that run is really gone" >&2
         exit 2
      fi
      sleep 5
      waited=$(( waited + 5 ))
   done
fi
trap 'rm -rf "$LOCK" 2>/dev/null || true' EXIT

# Validate the stage before anything deletes it, then stage under the lock:
# the snapshot directory is shared by every run.
validate_stage "$STAGE" || exit 2
# Staged after the lock.
stage_snapshot || { echo "run-local: staging failed" >&2; exit 2; }

# act's artifact AND cache servers need their directories to exist and a
# reachable bind address: when one is missing or unreachable, upload-artifact
# times out against an unreachable twirp endpoint, and actions/cache reports
# "reserveCache failed: Request timeout" and saves NOTHING (the restore half
# still misses, so a cold/warm pair silently measures two cold runs).
# Create the directories on every run.
#
# --artifact-server-addr / --cache-server-addr 127.0.0.1: act defaults both
# servers to its bridge address (10.2.0.2) while the job containers run with
# network=host, so neither uploader nor cache client reaches them ("Request
# timeout"). Loopback is reachable from a host-network container; verified
# with upload-artifact, and on the cache side by a cold/warm pair whose second
# run reports "Cache restored from key".
#
# One cache directory per architecture. actions/cache keys carry
# `runner.os`/`runner.arch` on GitHub; act's server DOES replay whatever the
# same key was saved with, so an amd64 run followed by an arm64 run restores
# the amd64 entries — including the `alr` binary setup-alire caches, which then
# dies with "Dynamic loader not found: /lib64/ld-linux-x86-64.so.2" inside the
# arm64 container. Suffixing the directory by architecture keeps a local
# amd64 validation and a local arm64 validation independent, as on GitHub.
ACT_CACHE_ROOT="/tmp/act-cache"
[[ -n "$ACT_ARCH" ]] && ACT_CACHE_ROOT+="/${ACT_ARCH//\//-}"
mkdir -p /tmp/act-artifacts "$ACT_CACHE_ROOT"

act_flags=(
   --rm
   --pull=false
   -W "$STAGE/.github/workflows/ci.yml"
   --artifact-server-path /tmp/act-artifacts
   --artifact-server-addr "${ACT_ARTIFACT_ADDR:-127.0.0.1}"
   --cache-server-path "$ACT_CACHE_ROOT"
   --cache-server-addr "${ACT_CACHE_ADDR:-127.0.0.1}"
)
[[ -n "$ACT_IMAGE" ]] && act_flags+=(-P "ubuntu-latest=$ACT_IMAGE")
[[ -n "$ACT_ARCH" ]] && act_flags+=(--container-architecture "$ACT_ARCH")
(( keep == 1 )) && act_flags+=(--reuse)

declare -a results=()
failed=0

# run_act LABEL JOB [MATRIX...]: one act invocation, logged and timed.
run_act () {
   local label="$1" job="$2"
   shift 2
   local log="$LOG_DIR/$label.log"
   echo "=== act: $label ($event)  (log: $log)"
   local cmd=("$ACT" "$event" "${act_flags[@]}" "${event_inputs[@]}" "$@")
   [[ -n "$job" ]] && cmd+=(-j "$job")
   cmd+=("${extra[@]}")
   local start=$SECONDS rc elapsed
   ( cd "$STAGE" && "${cmd[@]}" ) >"$log" 2>&1
   rc=$?
   elapsed=$(( SECONDS - start ))
   if (( rc == 0 )); then
      echo "    PASS ($elapsed s)"
      results+=("PASS  $label  ${elapsed}s")
   else
      echo "    FAIL ($elapsed s, rc=$rc) — last 40 lines:"
      tail -n 40 "$log" | sed 's/^/    | /'
      results+=("FAIL  $label  ${elapsed}s  $log")
      failed=1
   fi
}

if (( all == 1 )); then
   # One invocation, so the job graph (needs, stages, the `if:` scheme) runs as
   # it does on a runner. The event decides which jobs the workflow selects:
   # `push` runs the push subset, `pull_request` the full matrix.
   #
   # One job at a time: the runner image is amd64 emulated on Apple Silicon,
   # and act otherwise starts every ready job at once (--concurrent-jobs
   # defaults to the host CPU count). Eight parallel GNAT compilations under
   # emulation exhausted the host and gnat1 died with "Killed signal
   # terminated program gnat1". GitHub runs these jobs on separate machines;
   # serialising here gives the same verdict without the contention.
   label=workflow
   (( subset == 1 )) && label=workflow-push
   run_act "$label" "" --concurrent-jobs 1
else
   for job in "${jobs[@]}"; do
      # `act -j` also runs the job's `needs`, which is what makes a single job
      # reproducible on its own. The e2e matrix is fanned out per variant so
      # each variant gets its own log.
      variants=("")
      if [[ "$job" == "e2e" && ${#matrix[@]} -eq 0 ]]; then
         variants=(dumb xterm-256color)
      fi
      for variant in "${variants[@]}"; do
         args=()
         [[ -n "$variant" ]] && args+=(--matrix "term:$variant")
         (( ${#matrix[@]} > 0 )) && args+=("${matrix[@]}")
         run_act "$job${variant:+-$variant}" "$job" "${args[@]}"
         (( failed == 1 && continue_on_failure == 0 )) && break
      done
      (( failed == 1 && continue_on_failure == 0 )) && break
   done
fi

echo
echo "=== summary"
printf '%s\n' "${results[@]}"
exit "$failed"
