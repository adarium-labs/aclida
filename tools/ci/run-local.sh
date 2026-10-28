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
#   tools/ci/run-local.sh all                    # every job act can run
#   tools/ci/run-local.sh e2e --matrix term:dumb
#   tools/ci/run-local.sh --keep text-io-gates   # keep the container (debugging)
#   tools/ci/run-local.sh --arch linux/arm64 requirements
#
#   Extra arguments after `--` go to `act` verbatim.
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
#   ACT_LOG_DIR  log directory (default: /tmp/act-logs)
#
# Exit codes: 0 every requested job passed; 1 at least one job failed;
# 2 invalid invocation or act missing.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
LOG_DIR="${ACT_LOG_DIR:-/tmp/act-logs}"
STAGE="${ACT_STAGE:-/tmp/act-src}"
ACT="${ACT:-act}"
ACT_IMAGE="${ACT_IMAGE:-}"
ACT_ARCH="${ACT_ARCH:-}"

# Jobs act can run, cheapest first. Every job here is linux-only; a step whose
# runner act cannot emulate would be skipped by name. See
# docs/guide/how-to/run-ci-locally.md.
JOBS=(text-io-gates requirements build-crates unit-tests backend-gates
      e2e format-check pot-check trace-check report prove-flow)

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
}

keep=0
continue_on_failure=0
matrix=()
jobs=()
extra=()

usage () { sed -n '2,50p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

all=0
while (( $# > 0 )); do
   case "$1" in
      --list)    "$ACT" -l 2>/dev/null | sed -n '/Job ID/,$p'; exit $? ;;
      --keep)    keep=1; shift ;;
      --continue) continue_on_failure=1; shift ;;
      --arch)    ACT_ARCH="$2"; shift 2 ;;
      --image)   ACT_IMAGE="$2"; shift 2 ;;
      --matrix)  matrix+=(--matrix "$2"); shift 2 ;;
      -h|--help) usage; exit 0 ;;
      --)        shift; extra+=("$@"); break ;;
      all)       all=1; shift ;;
      -*)        echo "run-local: unknown option $1" >&2; usage >&2; exit 2 ;;
      *)         jobs+=("$1"); shift ;;
   esac
done

command -v "$ACT" >/dev/null 2>&1 || { echo "run-local: $ACT not found (brew install act)" >&2; exit 2; }
(( ${#jobs[@]} > 0 || all == 1 )) || { echo "run-local: no job given" >&2; usage >&2; exit 2; }

mkdir -p "$LOG_DIR"

# act names each container after the workflow and job, and its artifact/cache
# servers bind a fixed port on the act network, so two invocations collide even
# with separate staging dirs (the second fails to remove a volume the first
# still holds). Serialise instead: one run-local.sh at a time, machine-wide.
# ACT_LOCK overrides the lock path; a run waiting for it says so once.
LOCK="${ACT_LOCK:-/tmp/act-run.lock}"
if ! mkdir "$LOCK" 2>/dev/null; then
   echo "=== waiting for another run-local.sh (lock: $LOCK)"
   while ! mkdir "$LOCK" 2>/dev/null; do sleep 5; done
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

# Staged after the lock: the snapshot directory is shared by every run.
stage_snapshot || { echo "run-local: staging failed" >&2; exit 2; }

act_flags=(
   --rm
   --pull=false
   -W "$STAGE/.github/workflows/ci.yml"
   --artifact-server-path /tmp/act-artifacts
   --cache-server-path /tmp/act-cache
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
   echo "=== act: $label  (log: $log)"
   local cmd=("$ACT" push "${act_flags[@]}" "$@")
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
   # One invocation, so the job graph (needs, stages) runs as it does on a
   # runner. act still runs every job the workflow defines.
   #
   # One job at a time: the runner image is amd64 emulated on Apple Silicon,
   # and act otherwise starts every ready job at once (--concurrent-jobs
   # defaults to the host CPU count). Eight parallel GNAT compilations under
   # emulation exhausted the host and gnat1 died with "Killed signal
   # terminated program gnat1". GitHub runs these jobs on separate machines;
   # serialising here gives the same verdict without the contention.
   run_act workflow "" --concurrent-jobs 1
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
