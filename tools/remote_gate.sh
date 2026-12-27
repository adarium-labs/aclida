#!/usr/bin/env bash
# remote_gate.sh - run Aclida gate steps on a remote host over SSH, reliably.
#
#   tools/remote_gate.sh [--dry-run] [--resume] [--detach] <user@host> <branch|commit> <step>...
#   tools/remote_gate.sh --help
#
# Run it from inside the Aclida checkout (any subdirectory). What it does, in order:
#
#   1. push    local main -> host bare repo ~/git/aclida-next.git (fast-forward only).
#              The commit -> refs/heads/<branch> (forced). A bare commit argument goes to
#              refs/heads/remote-gate/<short12>. The bare repo is created (git init --bare)
#              when missing.
#   2. host    fast-forward the shared clone ~/workspaces/aclida-next to main: detached HEAD
#              -> fetch origin main:main; on main -> pull --ff-only origin main. The shared
#              clone is never checked out or reset. Each sibling of the commit's
#              tools/ci/siblings.txt must sit at its pin (read-only check: a mismatch is
#              exit 3 and no sibling is touched). The worktree ~/workspaces/aclida-<slug> is
#              created detached at the commit, or reused and `git reset --hard <commit>`ed
#              (untracked files are kept on purpose: obj/, lib/, bin/, .proof-cache/ and the
#              alire state survive for incremental builds). alire.lock files are never copied from
#              the shared clone: they are untracked and stale (an old GNAT pin), so each crate of a
#              slug worktree resolves its own dependencies at its first `alr build`. .proof-cache is
#              seeded with cp -a when absent, unless the prove step is requested: that step archives
#              the caches itself and proves cold (tools/prove_cold.sh; archives under
#              $REMOTE_GATE_STATE/proof-archive/; the 2 newest kept, older ones deleted: see prove_cold.sh).
#              The whole host preparation holds flock on /tmp/aclida-shared-clone.lock
#              (REMOTE_GATE_SHARED_LOCK; waits REMOTE_GATE_LOCK_WAIT seconds, then exit 3).
#              Per slug, the run takes a reservation ~/remote-gate/<slug>/.owner (run id, commit).
#              Liveness is decided on the host, by the detached runners: a runner of the slug is
#              alive when its pid file names a live process whose command line holds
#              ~/remote-gate/<slug>/<step>.runner (the command-line check guards against pid reuse).
#              While a runner of the slug is alive the reservation is LIVE, whatever the TTL:
#              a run without --resume is refused (exit 3, names the owner run, the commit and the
#              live step); --resume on the SAME commit takes it over without resetting the worktree
#              and without clearing any step state; before ANY requested step starts, every live
#              step of the slug is waited for (steps never share the worktree), and a live step that
#              was not requested is reported as an extra table row "<step> (inherited)" with its RC
#              (it counts in the failure total); --resume on another commit is refused (exit 3). With no runner alive, the owner is a local poller:
#              a second run is refused (exit 3, nothing touched) while it heartbeats within
#              REMOTE_GATE_RESERVE_TTL seconds (default 600), --resume on the same commit takes it
#              over, and past the TTL the reservation is taken over (the reset is safe then).
#              The reservation is released by the end of a run, and by the exit trap (EXIT, INT,
#              TERM, HUP) only if no runner of the slug is alive; otherwise it is kept and the exact
#              --resume command line is printed. The trap never kills a detached step.
#              Controller fence: the run id is the controller token written in .owner; a takeover
#              replaces it. Every step launch, the --resume live-step snapshot, the heartbeat, the
#              release and the reservation decision run under flock ~/remote-gate/<slug>/.lock,
#              and a launch first checks that .owner still carries this run's token: a superseded
#              controller launches nothing (exit 3, "controller superseded by run <owner>") and
#              never touches .owner.
#   3. steps   each step is launched DETACHED on the host (setsid; pid in <step>.pid). It writes
#              ~/remote-gate/<slug>/<step>.log, then .meta (start, end, head), then .rc (exit
#              code). This script polls the .rc every REMOTE_GATE_POLL_SECONDS (default 20).
#              An SSH drop or Ctrl-C does not kill a step: rerun with --resume to pick results up.
#              Heavy steps run under flock /tmp/aclida-heavy.lock (one heavy job per host).
#              Steps run one after another; a failing step is recorded and the next one runs.
#   4. report  table: step | RC | duration | host | tested HEAD (HEAD read on the host worktree).
#              Duration includes the wait for the heavy lock.
#
# Options
#   --dry-run  print the plan (push targets, worktree, sibling pins, commands). No ssh, no push.
#   --resume   a step whose .rc matches the commit and the command is reused, not re-run; a step still running
#              (runner alive) is waited for; any other step runs. Without --resume, the stale
#              .rc/.meta of the requested steps are removed first, and a runner still alive on the
#              slug makes the run fail with exit 3 (before anything is reset or cleared).
#   --detach   start the run detached and return at once (a few seconds) with `state=accepted run=<id>`.
#              The arguments are validated here first (usage, host, steps, ref to commit): an error is
#              exit 2 with no ssh and no state. Then tools/gate_detach.py starts a pilot that runs this
#              script without --detach, with the same arguments and the commit frozen: a ref that moved
#              meanwhile is exit 3 (the pilot passes --expect-sha). Read the outcome with
#              `gmake remote-gate-wait RUN=<id>` (bounded wait, no ssh). Not with --dry-run (exit 2).
#   --expect-sha <commit>  INTERNAL: posed by the detached pilot (tools/gate_detach.py). The run refuses
#              (exit 3, nothing pushed) when the ref no longer resolves to this commit. Not with
#              --detach or --dry-run (exit 2). No environment variable is read for this.
#
# Exit codes
#   0  every step RC 0
#   1  a step failed (RC != 0) or was lost (its runner died without an .rc)
#   2  usage: unknown step or argument, malformed host, unknown ref. Nothing is pushed.
#   3  preflight or host error: sibling pin mismatch, cannot fast-forward main, shared clone
#      missing, push rejected, host unreachable while polling
#
# <user@host> has no default user: heziode@paseo-agents (VPS), pc-amd@pc-amd-wsl (tower).
#
# Step allowlist: tools/gate_steps.txt, the table shared with tools/local_gate.sh (so the local and
# the remote closing lines cannot drift). `--help` lists it. cwd = host worktree root. Argument
# syntax: step:NAME=value[:NAME=value...] (pre-review: BASE=<ref>, PRE_REVIEW_ALLOW=<CAT,CAT>; see
# tools/local_gate.sh). PRE_REVIEW_ALLOW is a human waiver passed on the step's command line; the
# caller's environment is never forwarded (the runner unsets it), and a waiver shows as a "waiver"
# line under the table. --resume reuses a result only for the same commit and the same command
# (the .runner and the .meta carry the command in clear as command=, and command_b64 is what a
# --resume compares). The steps that matter for the closing line:
#
#   build-style-dev / build-style-release   cd libs/style && alr build [--release]   heavy yes
#   prove-diff-<crate>   tools/prove_diff.sh <crate>, one row per proved crate        heavy no
#                  (a crate with no usable capture, or whose capture has no analysis
#                  summary, exits 1: see tools/prove_diff.sh, the RC contract)
#   flow           tools/ci/run_prove_flow.sh, as the CI prove-flow job: the log goes to
#                  $REMOTE_GATE_STATE (outside the worktree); a `prove.sh: dependency` line
#                  in it fails the step                                              heavy yes
#
# Preset
#   closing        the full project closing line, in this order, one table row per step (the
#                  line `preset closing ...` of tools/gate_steps.txt). Give it alone.
#   fast           ci-local-fast then coverage (the line `preset fast ...`). Give it alone.
#
# Environment (ops and test overrides)
#   REMOTE_GATE_SSH              ssh executable (default: ssh; a path without spaces)
#   REMOTE_GATE_POLL_SECONDS     poll interval in seconds (default: 20)
#   REMOTE_GATE_MAX_POLL_FAILS   consecutive ssh failures tolerated while polling (default: 30)
#   REMOTE_GATE_SHARED_LOCK      host lock for the shared-clone preparation (default:
#                                /tmp/aclida-shared-clone.lock)
#   REMOTE_GATE_LOCK_WAIT        seconds to wait for that lock (default: 300)
#   REMOTE_GATE_RESERVE_TTL      seconds without a heartbeat before a slug reservation expires,
#                                when no runner of the slug is alive (default: 600; keep it above
#                                the poll interval)
#   REMOTE_GATE_HEAVY_LOCK       lock file on the host for heavy steps (default:
#                                /tmp/aclida-heavy.lock, shared with the other heavy jobs)
#   REMOTE_GATE_STEP_TABLE       TEST ONLY: a file of lines name|heavy|ARGNAME|command that
#                                replaces the allowlist (an empty ARGNAME means no argument)
#
# Host layout: ~/git/aclida-next.git (bare repo), ~/workspaces/aclida-next (shared clone),
# ~/workspaces/aclida-<slug> (worktrees), ~/workspaces/<sibling> (checked, never modified),
# ~/remote-gate/<slug>/ (<step>.log .rc .meta .pid .runner). Each remote command exports
# ~/.alire/bin and ~/.local/bin on PATH, because non-login SSH shells do not have them.
#
# Ctrl-C stops only the local wait. Detached steps keep running (the reservation stays while one
# runs); rerun with --resume.

set -euo pipefail

SHARED_NAME=aclida-next
SSH_BIN=${REMOTE_GATE_SSH:-ssh}
POLL_SECONDS=${REMOTE_GATE_POLL_SECONDS:-20}
MAX_POLL_FAILS=${REMOTE_GATE_MAX_POLL_FAILS:-30}
SHARED_LOCK=${REMOTE_GATE_SHARED_LOCK:-/tmp/aclida-shared-clone.lock}
LOCK_WAIT=${REMOTE_GATE_LOCK_WAIT:-300}
RESERVE_TTL=${REMOTE_GATE_RESERVE_TTL:-600}
# The step table (shared with tools/local_gate.sh) and its presets.
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
GATE_STEPS_FILE=$HERE/gate_steps.txt
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=20 -o ServerAliveInterval=30 -o ServerAliveCountMax=6)
# The remote shell expands $HOME and $PATH, so the single quotes are intended.
# shellcheck disable=SC2016
REMOTE_PATH_CMD='export PATH="$HOME/.alire/bin:$HOME/.local/bin:$PATH"'

die_usage() { echo "remote-gate: $*" >&2; exit 2; }
die() { echo "remote-gate: $*" >&2; exit 3; }

# ---------------------------------------------------------------------------
# Step allowlist: name|heavy|ARGNAME|command (the command runs in the worktree root)
# ---------------------------------------------------------------------------
step_table() {
   if [ -n "${REMOTE_GATE_STEP_TABLE:-}" ]; then
      [ -r "$REMOTE_GATE_STEP_TABLE" ] || die_usage "REMOTE_GATE_STEP_TABLE: cannot read $REMOTE_GATE_STEP_TABLE"
      echo "remote-gate: WARNING: step table overridden by REMOTE_GATE_STEP_TABLE (test only)" >&2
      cat -- "$REMOTE_GATE_STEP_TABLE"
      return 0
   fi
   [ -r "$GATE_STEPS_FILE" ] || die_usage "cannot read the step table $GATE_STEPS_FILE"
   cat -- "$GATE_STEPS_FILE"
}

declare -A T_HEAVY=() T_ARG=() T_CMD=() P_STEPS=()
ALL_STEPS=()
PRESET_NAMES=()

# Reads the step table (name|heavy|ARGNAME|command lines and `preset NAME step...` lines).
load_step_table() {
   local table name heavy argname cmd rest p
   table=$(step_table) || die_usage "cannot read the step table"
   while IFS= read -r line; do
      case "$line" in ''|'#'*) continue ;; esac
      if [[ "$line" == "preset "* ]]; then
         rest=${line#preset }
         p=${rest%% *}
         P_STEPS[$p]=${rest#"$p"}
         P_STEPS[$p]=${P_STEPS[$p]# }
         PRESET_NAMES+=("$p")
         continue
      fi
      IFS='|' read -r name heavy argname cmd <<<"$line"
      ALL_STEPS+=("$name")
      T_HEAVY[$name]=$heavy
      T_ARG[$name]=$argname
      T_CMD[$name]=$cmd
   done <<<"$table"
}

print_help() {
   cat <<EOF
usage: tools/remote_gate.sh [--dry-run] [--resume] [--detach] <user@host> <branch|commit> <step>...

Runs gate steps on a remote host over SSH. Full description: head of tools/remote_gate.sh.
--detach starts the run in the background and returns a run id (read it with gmake remote-gate-wait RUN=<id>).

steps (heavy steps run under flock /tmp/aclida-heavy.lock):
EOF
   local name
   for name in "${ALL_STEPS[@]}"; do
      printf '  %-14s heavy=%-3s %s\n' "$name" "${T_HEAVY[$name]}" "${T_CMD[$name]}"
   done
   echo
   echo "presets (one table row per expanded step; give a preset alone):"
   local p
   for p in "${PRESET_NAMES[@]}"; do
      echo "  $p  ${P_STEPS[$p]}"
   done
   echo "                 closing is the full project closing line; fast is ci-local-fast then coverage"
}

# ---------------------------------------------------------------------------
# Requested steps: validated before anything is pushed
# ---------------------------------------------------------------------------
REQ_NAMES=()
REQ_CMDS=()
REQ_HEAVY=()
REQ_ARGS=()

# Validates one request (step, or step:NAME=value[:NAME=value...]) and appends it to the request arrays.
# The rules are those of tools/local_gate.sh: BASE is a ref; PRE_REVIEW_ALLOW is a human waiver, a
# comma-separated list of uppercase categories, passed space-separated (pre_review.sh reads it so).
# It is never taken from the caller's environment (the runner unsets it).
parse_request() {
   local tok=$1 name piece key value cmd existing a ok args="" seen=" "
   local -a pieces=() allowed=()
   name=${tok%%:*}
   [[ -n ${T_CMD[$name]+x} ]] || die_usage "unknown step '$name' (allowed: ${ALL_STEPS[*]})"
   cmd=${T_CMD[$name]}
   if [ "$name" != "$tok" ]; then
      IFS=':' read -r -a pieces <<<"${tok#*:}"
   fi
   for piece in "${pieces[@]}"; do
      [ -n "${T_ARG[$name]}" ] || die_usage "step '$name' takes no argument"
      [[ "$piece" == *=* ]] || die_usage "step '$name': argument must be NAME=<value>, got '$piece'"
      key=${piece%%=*}
      value=${piece#*=}
      IFS=',' read -r -a allowed <<<"${T_ARG[$name]}"
      ok=0
      for a in "${allowed[@]}"; do
         [ "$a" = "$key" ] && ok=1
      done
      [ "$ok" = 1 ] || die_usage "step '$name': unknown argument '$key' (allowed: ${T_ARG[$name]})"
      [[ "$seen" != *" $key "* ]] || die_usage "step '$name': argument $key given twice"
      seen+="$key "
      case "$key" in
         PRE_REVIEW_ALLOW)
            [[ "$value" =~ ^[A-Z0-9_]+(,[A-Z0-9_]+)*$ ]] \
               || die_usage "step '$name': invalid PRE_REVIEW_ALLOW '$value' (uppercase categories, comma-separated)"
            value=${value//,/ }
            if [[ "$value" == *" "* ]]; then value="'$value'"; fi
            ;;
         *)
            [[ "$value" =~ ^[A-Za-z0-9._/-]+$ ]] || die_usage "step '$name': invalid $key value '$value'"
            ;;
      esac
      cmd+=" $key=$value"
      args+=" $key=$value"
   done
   for existing in "${REQ_NAMES[@]}"; do
      [ "$existing" != "$name" ] || die_usage "step '$name' requested twice"
   done
   REQ_NAMES+=("$name")
   REQ_CMDS+=("$cmd")
   REQ_HEAVY+=("${T_HEAVY[$name]}")
   REQ_ARGS+=("${args# }")
}

# ---------------------------------------------------------------------------
# Remote transport: the script travels base64-encoded on stdin of a remote bash,
# so no remote quoting is needed. Every call goes through $SSH_BIN.
# ---------------------------------------------------------------------------
remote_bash() { # $1: script text
   local payload
   payload=$(printf '%s\n' "$1" | base64 | tr -d '\n')
   "$SSH_BIN" "${SSH_OPTS[@]}" "$HOST" "$REMOTE_PATH_CMD; printf '%s' '$payload' | base64 -d | bash"
}

ensure_bare_script() {
   cat <<'EOF'
set -eu
mkdir -p "$HOME/git"
if [ ! -d "$HOME/git/aclida-next.git" ]; then
  git init -q --bare "$HOME/git/aclida-next.git"
  echo "remote-gate: created bare repo ~/git/aclida-next.git"
fi
EOF
}

# Assignment of the host state directory, evaluated on the host ($HOME and $SLUG expand there).
host_dir_line() {
   # shellcheck disable=SC2016
   printf 'D="$HOME/remote-gate/$SLUG"\n'
}

# Host-side liveness of a detached runner (shell function text, needs $D = ~/remote-gate/<slug>).
# A runner is alive when its pid file names a live process whose command line holds the path
# "$D/<step>.runner" (launched as `setsid bash $D/<step>.runner`). The command-line check guards
# against pid reuse: a recycled pid that belongs to another program is not our runner.
liveness_lib() {
   cat <<'EOF'
runner_alive() { # $1: step
  local pid cmd
  [ -f "$D/$1.pid" ] || return 1
  pid=$(cat "$D/$1.pid" 2>/dev/null) || return 1
  [[ "$pid" =~ ^[0-9]+$ ]] || return 1
  kill -0 "$pid" 2>/dev/null || return 1
  if [ -r "/proc/$pid/cmdline" ]; then
    cmd=$(tr '\0' ' ' 2>/dev/null <"/proc/$pid/cmdline") || return 1
  else
    cmd=$(ps -p "$pid" -o args= 2>/dev/null) || return 1
  fi
  case "$cmd" in *"$D/$1.runner"*) return 0 ;; *) return 1 ;; esac
}
# Prints the first step of the slug whose runner is alive; non-zero when none is.
live_runner_step() {
  local pf s
  for pf in "$D"/*.pid; do
    [ -f "$pf" ] || continue
    s=$(basename "$pf" .pid)
    if runner_alive "$s"; then printf '%s' "$s"; return 0; fi
  done
  return 1
}
EOF
}

# Per-slug controller fence (shell function text, needs $D): slug_lock takes flock on $D/.lock
# through fd 8, held until the host script ends. A runner is started with fd 8 closed.
slug_lock_lib() {
   printf 'LOCK_WAIT=%q\n' "$LOCK_WAIT"
   cat <<'EOF'
slug_lock() { mkdir -p "$D" && exec 8>>"$D/.lock" && flock -w "$LOCK_WAIT" 8; }
EOF
}

# State of one step, read on the host: "running", "lost", or "done <rc> <head> <start> <end> <cmd_b64>"
# (every field is printed, "?" when missing: record_result validates them on the controller side).
state_script() { # $1: step
   printf 'STEP=%q\nSLUG=%q\nRUN_ID=%q\n' "$1" "$SLUG" "$RUN_ID"
   cat <<'EOF'
D="$HOME/remote-gate/$SLUG"
EOF
   liveness_lib
   cat <<'EOF'
# state poll: heartbeat, keeps this run's reservation fresh while it polls; under the slug lock
# (skipped when busy) and only while .owner carries this run's token
if [ -d "$D" ] && exec 8>>"$D/.lock" && flock -n 8 && grep -qx "run=$RUN_ID" "$D/.owner" 2>/dev/null; then
  touch "$D/.owner"
fi
exec 8>&-
state_done() {
  # Every field is always printed: "?" when missing or empty, so an empty .rc or .meta can never shift
  # the fields the reader splits. sed fails when .meta is missing; the "?" then makes the result not
  # match the commit. The reader (record_result) validates them.
  local rc head start end cmd
  rc=$(cat "$D/$STEP.rc" 2>/dev/null)
  head=$(sed -n 's/^head=//p' "$D/$STEP.meta" 2>/dev/null)
  start=$(sed -n 's/^start=//p' "$D/$STEP.meta" 2>/dev/null)
  end=$(sed -n 's/^end=//p' "$D/$STEP.meta" 2>/dev/null)
  cmd=$(sed -n 's/^command_b64=//p' "$D/$STEP.meta" 2>/dev/null)
  printf 'done %s %s %s %s %s\n' "${rc:-?}" "${head:-?}" "${start:-?}" "${end:-?}" "${cmd:-?}"
}
# The runner writes its .rc before it exits. Looking at the .rc first and the process second is
# racy: a runner that finishes in between reads as lost. So a runner found dead is checked for its
# .rc once more before it counts as lost.
if [ -f "$D/$STEP.rc" ]; then
  state_done
elif runner_alive "$STEP"; then
  echo running
elif [ -f "$D/$STEP.rc" ]; then
  state_done
else
  echo lost
fi
EOF
}

# The runner executes one step on the host, fully detached from the SSH session. It leaves its
# <step>.pid in place: liveness is judged by the process (liveness_lib), and a removal after the
# .rc could delete the pid of the runner that a controller launched in the meantime.
runner_script() { # $1: step  $2: command  $3: heavy
   local cmd_b64
   cmd_b64=$(printf '%s' "$2" | base64 | tr -d '\n')
   printf 'SLUG=%q\nSTEP=%q\nHEAVY=%q\nHEAVY_LOCK=%q\nCMD_B64=%q\n' \
      "$SLUG" "$1" "$3" "${REMOTE_GATE_HEAVY_LOCK:-/tmp/aclida-heavy.lock}" "$cmd_b64"
   # The command in clear, for whoever reads the runner (a waiver is visible here); CMD_B64 is what runs.
   printf '# command=%s\n' "$2"
   cat <<'EOF'
export PATH="$HOME/.alire/bin:$HOME/.local/bin:$PATH"
D="$HOME/remote-gate/$SLUG"
WT="$HOME/workspaces/aclida-$SLUG"
CMD=$(printf '%s' "$CMD_B64" | base64 -d)
# Scratch files of a step go to its state dir, never to the worktree (a later TREE check stays clean).
export REMOTE_GATE_STATE="$D" REMOTE_GATE_SLUG="$SLUG" REMOTE_GATE_STEP="$STEP"
# Same environment as the local driver: a terminal colour hint would change the style tests, and an
# operator's PRE_REVIEW_ALLOW reaches a step only as a request argument.
unset COLORFGBG PRE_REVIEW_ALLOW
cd "$WT" || exit 125
head=$(git rev-parse HEAD)
printf '== %s at %s\n' "$STEP" "$head" > "$D/$STEP.log"
start=$(date +%s)
if [ "$HEAVY" = yes ]; then
  flock -F "$HEAVY_LOCK" bash -c "$CMD" >> "$D/$STEP.log" 2>&1
else
  bash -c "$CMD" >> "$D/$STEP.log" 2>&1
fi
rc=$?
end=$(date +%s)
printf 'start=%s\nend=%s\nhead=%s\ncommand=%s\ncommand_b64=%s\n' \
  "$start" "$end" "$head" "$CMD" "$CMD_B64" > "$D/$STEP.meta.tmp"
mv -f "$D/$STEP.meta.tmp" "$D/$STEP.meta"
printf '%s\n' "$rc" > "$D/$STEP.rc.tmp"
mv -f "$D/$STEP.rc.tmp" "$D/$STEP.rc"
EOF
}

launch_script() { # $1: step  $2: runner text
   local runner_b64
   runner_b64=$(printf '%s\n' "$2" | base64 | tr -d '\n')
   printf 'SLUG=%q\nSTEP=%q\nRUN_ID=%q\nRUNNER_B64=%q\n' "$SLUG" "$1" "$RUN_ID" "$runner_b64"
   host_dir_line
   liveness_lib
   slug_lock_lib
   cat <<'EOF'
set -euo pipefail
# Controller fence: prints "launched", "superseded <owner run>" (nothing launched) or "busy".
slug_lock || { echo busy; exit 0; }
owner=$(sed -n 's/^run=//p' "$D/.owner" 2>/dev/null) || owner=""
if [ "$owner" != "$RUN_ID" ]; then echo "superseded ${owner:-none}"; exit 0; fi
printf '%s' "$RUNNER_B64" | base64 -d > "$D/$STEP.runner"
rm -f "$D/$STEP.rc" "$D/$STEP.meta"
setsid bash "$D/$STEP.runner" </dev/null >/dev/null 2>&1 8>&- &
echo "$!" > "$D/$STEP.pid"
# Return once the runner shows its own command line (or already finished), so the next poll
# cannot read a half-started process as lost, and a --resume snapshot taken after this lock
# sees the runner.
for _ in $(seq 50); do
  runner_alive "$STEP" && break
  [ -f "$D/$STEP.rc" ] && break
  sleep 0.1
done
echo launched
EOF
}

# Steps of the slug whose runner is alive on the host, one per line. Taken under the slug lock,
# after this run's token is in .owner: no runner of a former controller can start after it.
live_steps_script() {
   printf 'SLUG=%q\n' "$SLUG"
   host_dir_line
   liveness_lib
   slug_lock_lib
   cat <<'EOF'
slug_lock || { echo "remote-gate: slug lock $D/.lock busy for ${LOCK_WAIT}s" >&2; exit 3; }
for pf in "$D"/*.pid; do
  [ -f "$pf" ] || continue
  s=$(basename "$pf" .pid)
  if runner_alive "$s"; then echo "$s"; fi
done
EOF
}

# Guarded release of this run's reservation of the slug. Prints "notours" (not the owner),
# "kept <step>" (a runner of the slug is still alive on the host: nothing is released),
# "busy" (slug lock not obtained: nothing is released) or "released". Never touches a runner.
release_script() {
   printf 'SLUG=%q\nRUN_ID=%q\n' "$SLUG" "$RUN_ID"
   host_dir_line
   liveness_lib
   slug_lock_lib
   cat <<'EOF'
# guarded release, under the slug lock: only by the token owner, only when no runner is alive
if [ ! -f "$D/.owner" ]; then echo notours
elif ! slug_lock; then echo busy
elif ! grep -qx "run=$RUN_ID" "$D/.owner" 2>/dev/null; then echo notours
elif live=$(live_runner_step); then echo "kept $live"
else rm -f "$D/.owner"; echo released
fi
EOF
}

# Host preparation: shared clone ff, sibling pins, worktree, lock files, cache seed.
prepare_script() {
   local i
   printf 'SHA=%q\nMAIN_SHA=%q\nBRANCH=%q\nSLUG=%q\nRESUME=%q\nRUN_ID=%q\nLOCK_FILE=%q\nLOCK_WAIT=%q\nRESERVE_TTL=%q\n' \
      "$SHA" "$MAIN_SHA" "$BRANCH" "$SLUG" "$RESUME" "$RUN_ID" "$SHARED_LOCK" "$LOCK_WAIT" "$RESERVE_TTL"
   printf 'steps=('; printf ' %q' "${REQ_NAMES[@]}"; printf ' )\n'
   printf 'pins=('
   for i in "${!PIN_NAMES[@]}"; do printf ' %q' "${PIN_NAMES[$i]} ${PIN_SHAS[$i]}"; done
   printf ' )\n'
   host_dir_line
   liveness_lib
   slug_lock_lib
   cat <<'EOF'
set -euo pipefail
die() { echo "remote-gate: $*" >&2; exit 3; }
SHARED="$HOME/workspaces/aclida-next"
WT="$HOME/workspaces/aclida-$SLUG"
STATE=$D

[ -d "$SHARED/.git" ] || die "shared clone missing: $SHARED (see AGENTS.md, Remote hosts)"

# Serialise the whole preparation: git on the shared clone is not safe under concurrent
# runs (index and ref locks), and the reservation check below must not race another run.
mkdir -p "$STATE"
exec 9>"$LOCK_FILE" || die "cannot open $LOCK_FILE"
flock -w "$LOCK_WAIT" 9 || die "shared clone busy: $LOCK_FILE held for ${LOCK_WAIT}s by another gate run on this host"
# Controller fence: the reservation decision, the worktree reset and the token switch below are
# atomic against step launches of the slug (a launch holds the same lock and checks the token).
slug_lock || die "slug $SLUG busy: $D/.lock held for ${LOCK_WAIT}s"

# Reservation of the slug. A runner of the slug that is alive on the host decides first, whatever
# the owner file or its age say: the worktree must not be reset under a running step.
OWNER="$STATE/.owner"
o_run=unknown
o_sha=""
if [ -f "$OWNER" ]; then
  o_run=$(sed -n 's/^run=//p' "$OWNER")
  o_sha=$(sed -n 's/^sha=//p' "$OWNER")
fi
KEEP_WT=0
if live_step=$(live_runner_step); then
  live_sha=$(git -C "$WT" rev-parse HEAD 2>/dev/null) || live_sha=$o_sha
  if [ "$RESUME" = 1 ] && [ "$live_sha" = "$SHA" ]; then
    echo "remote-gate: taking over the reservation of run $o_run (same commit, --resume): step $live_step is still running, worktree and step state kept"
    KEEP_WT=1
  elif [ "$RESUME" = 1 ]; then
    die "slug $SLUG is busy: run $o_run holds it for ${live_sha:0:12} (step $live_step still running on the host); --resume only takes over the same commit, wait for that step"
  else
    die "slug $SLUG is busy: run $o_run holds it for ${live_sha:0:12} (step $live_step still running on the host); wait for it, or rerun with --resume on the same commit"
  fi
elif [ -f "$OWNER" ]; then
  # No runner alive: the owner is a local poller that is alive (heartbeat within the TTL) or gone.
  mtime=$(stat -c %Y "$OWNER" 2>/dev/null) || mtime=0
  age=$(( $(date +%s) - mtime ))
  if [ "$age" -lt "$RESERVE_TTL" ] && [ "$o_run" != "$RUN_ID" ]; then
    if [ "$RESUME" = 1 ] && [ "$o_sha" = "$SHA" ]; then
      echo "remote-gate: taking over the reservation of run $o_run (same commit, --resume)"
    else
      die "slug $SLUG is busy: run $o_run holds it for ${o_sha:0:12} (last heartbeat ${age}s ago, expires after ${RESERVE_TTL}s); wait for that run, or rerun with --resume on the same commit"
    fi
  fi
fi

# 1. shared clone to main: never checked out, never reset
if head_ref=$(git -C "$SHARED" symbolic-ref -q HEAD); then
  [ "$head_ref" = refs/heads/main ] || die "shared clone is on $head_ref; expected main or a detached HEAD"
  git -C "$SHARED" pull -q --ff-only origin main \
    || die "shared clone: cannot fast-forward main to ${MAIN_SHA:0:12} (diverged?)"
else
  git -C "$SHARED" fetch -q origin main:main \
    || die "shared clone: cannot fast-forward main to ${MAIN_SHA:0:12} (diverged?)"
fi
[ "$(git -C "$SHARED" rev-parse refs/heads/main)" = "$MAIN_SHA" ] \
  || die "shared clone: main is not at ${MAIN_SHA:0:12} after the update"

# 2. the commit, from the bare repo
git -C "$SHARED" fetch -q origin "+refs/heads/$BRANCH:refs/remotes/origin/$BRANCH" \
  || die "fetch of refs/heads/$BRANCH from the host bare repo failed"
[ "$(git -C "$SHARED" rev-parse --verify -q "$SHA^{commit}")" = "$SHA" ] \
  || die "commit ${SHA:0:12} is not reachable from refs/heads/$BRANCH"

# 3. siblings at their pins (read only)
for p in "${pins[@]}"; do
  read -r name pin <<<"$p"
  dir="$HOME/workspaces/$name"
  [ -d "$dir" ] || die "sibling $name: directory $dir is missing"
  have=$(git -C "$dir" rev-parse HEAD 2>/dev/null) || die "sibling $name: $dir is not a git checkout"
  [ "$have" = "$pin" ] || die "sibling $name: host $have != pin $pin"
done

# 4. worktree: create detached, or reuse and reset
if [ -e "$WT" ]; then
  wt_common=$(cd "$WT" 2>/dev/null && cd "$(git rev-parse --git-common-dir)" && pwd -P) || wt_common=""
  sh_common=$(cd "$SHARED/.git" && pwd -P)
  [ -n "$wt_common" ] && [ "$wt_common" = "$sh_common" ] || die "$WT exists but is not a worktree of $SHARED"
  if [ "$KEEP_WT" = 1 ]; then
    echo "remote-gate: kept worktree $WT (a step is running on it)"
  else
    git -C "$WT" reset -q --hard "$SHA" || die "reset of $WT to ${SHA:0:12} failed"
    echo "remote-gate: reused worktree $WT"
  fi
else
  git -C "$SHARED" worktree add -q --detach "$WT" "$SHA" || die "git worktree add $WT failed"
  echo "remote-gate: created worktree $WT"
fi
[ "$(git -C "$WT" rev-parse HEAD)" = "$SHA" ] || die "worktree $WT HEAD is not ${SHA:0:12}"

# 5. no alire.lock is copied from the shared clone (untracked, stale): each crate resolves its own
#    dependencies at its first `alr build`. Proof cache seed only, and not when a prove step is
#    requested: that step archives the caches and proves cold (tools/prove_cold.sh), so a seed
#    would only be archived unused.
proving=0
for s in "${steps[@]}"; do
  [ "$s" = prove ] && proving=1
done
if [ "$proving" = 1 ]; then
  echo "remote-gate: prove requested: .proof-cache not seeded from the shared clone"
elif [ ! -e "$WT/.proof-cache" ] && [ -d "$SHARED/.proof-cache" ]; then
  cp -a "$SHARED/.proof-cache" "$WT/.proof-cache"
  echo "remote-gate: seeded .proof-cache from the shared clone"
fi

# 6. step state: without --resume, clear the stale results of the requested steps (no runner of
#    the slug is alive here: a live one was refused above)
mkdir -p "$STATE"
for s in "${steps[@]}"; do
  [ "$RESUME" = 1 ] || rm -f "$STATE/$s.rc" "$STATE/$s.meta"
done
printf 'run=%s\nsha=%s\nstarted=%s\n' "$RUN_ID" "$SHA" "$(date +%s)" > "$OWNER.tmp"
mv -f "$OWNER.tmp" "$OWNER"
echo "remote-gate: host worktree $WT at ${SHA:0:12}, slug $SLUG reserved by run $RUN_ID"
EOF
}

# ---------------------------------------------------------------------------
# Polling and results
# ---------------------------------------------------------------------------
QSTATE=""
query_state() { # $1: step; sets QSTATE; returns non-zero on an SSH failure
   local out
   if out=$(remote_bash "$(state_script "$1")"); then
      QSTATE=$out
      return 0
   fi
   return 1
}

# Waits until the step is no longer running. Sets QSTATE to "done ..." or "lost".
wait_done() { # $1: step
   local step=$1 fails=0
   while :; do
      if query_state "$step"; then
         fails=0
         case "$QSTATE" in
            running) ;;
            *) return 0 ;;
         esac
      else
         fails=$((fails + 1))
         echo "remote-gate: ssh to $HOST failed while polling $step ($fails/$MAX_POLL_FAILS)" >&2
         if [ "$fails" -ge "$MAX_POLL_FAILS" ]; then
            die "giving up on $step: $HOST unreachable; the step keeps running detached, rerun with --resume"
         fi
      fi
      sleep "$POLL_SECONDS"
   done
}

R_STEP=()
R_RC=()
R_DUR=()
R_HEAD=()
record() { R_STEP+=("$1"); R_RC+=("$2"); R_DUR+=("$3"); R_HEAD+=("$4"); }

# Records a step result from the host fields (rc head start end). An RC that is not an integer
# (empty or garbled .rc) is recorded as "lost", the existing marker of a step with no usable result,
# and counts as a failure. A start or end that is not an integer (missing .meta field) gives the
# duration "-" and keeps the RC. The arithmetic only runs on validated integers (10# : no octal).
record_result() { # $1: row label  $2: rc  $3: head  $4: start  $5: end
   local label=$1 rc=$2 head=$3 start=$4 end=$5 dur=-
   [[ $rc =~ ^[0-9]+$ ]] || rc=lost
   if [[ $start =~ ^[0-9]+$ && $end =~ ^[0-9]+$ ]] && [ "$((10#$end))" -ge "$((10#$start))" ]; then
      dur="$((10#$end - 10#$start))s"
   fi
   record "$label" "$rc" "$dur" "${head:0:12}"
}

run_step() { # $1: step  $2: command  $3: heavy
   local step=$1 cmd=$2 heavy=$3 rc head start end cmd_b64 want_b64
   # A result is reused only for the same commit AND the same command: a waiver added or dropped
   # since the result was made changes what the step checked.
   want_b64=$(printf '%s' "$cmd" | base64 | tr -d '\n')
   while :; do
      query_state "$step" || die "ssh to $HOST failed while reading the state of $step"
      case "$QSTATE" in
         running)
            echo "remote-gate: $step is still running on the host; waiting" >&2
            wait_done "$step"
            continue ;;
         done\ *)
            read -r _ rc head start end cmd_b64 <<<"$QSTATE"
            if [ "$RESUME" = 1 ] && [ "$head" = "$SHA" ] && [ "$cmd_b64" = "$want_b64" ]; then
               echo "remote-gate: reused $step (RC $rc at ${head:0:12})" >&2
               record_result "$step" "$rc" "$head" "$start" "$end"
               return 0
            fi ;;
      esac
      break
   done
   local out
   out=$(remote_bash "$(launch_script "$step" "$(runner_script "$step" "$cmd" "$heavy")")") \
      || die "ssh to $HOST failed while launching $step"
   case "$out" in
      launched) ;;
      superseded\ *) die "controller superseded by run ${out#superseded } — not launching $step" ;;
      busy) die "slug $SLUG busy: ~/remote-gate/$SLUG/.lock held for ${LOCK_WAIT}s on $HOST — not launching $step" ;;
      *) die "unexpected answer from $HOST while launching $step: $out" ;;
   esac
   echo "remote-gate: launched $step on $HOST (polling every ${POLL_SECONDS}s)" >&2
   wait_done "$step"
   if [ "$QSTATE" = lost ]; then
      record "$step" "lost" "-" "-"
      return 0
   fi
   read -r _ rc head start end _ <<<"$QSTATE"
   record_result "$step" "$rc" "$head" "$start" "$end"
}

# The exact command line that picks the run up again.
resume_command() {
   local c s
   c=$(printf 'tools/remote_gate.sh --resume %q %q' "$HOST" "$REF")
   for s in "${ARG_STEPS[@]}"; do c+=$(printf ' %q' "$s"); done
   printf '%s' "$c"
}

# Releases the reservation unless a runner of the slug is still alive on the host. Used at the
# end of a run and by the exit trap. Never kills a runner: a live step keeps the reservation.
RESERVED=0
finish_reservation() {
   local out
   RESERVED=0
   if out=$(remote_bash "$(release_script)"); then
      case "$out" in
         kept\ *)
            echo "remote-gate: reservation of $SLUG kept: step ${out#kept } is still running on $HOST (never killed)" >&2
            echo "remote-gate: pick the results up with: $(resume_command)" >&2 ;;
         busy)
            echo "remote-gate: warning: reservation of $SLUG not released: ~/remote-gate/$SLUG/.lock held for ${LOCK_WAIT}s on $HOST (it expires after ${RESERVE_TTL}s)" >&2 ;;
      esac
   else
      echo "remote-gate: warning: $HOST unreachable, reservation of $SLUG not released; steps may still be running there" >&2
      echo "remote-gate: pick the results up with: $(resume_command)" >&2
   fi
}

on_exit() {
   local rc=$?
   trap - EXIT INT TERM HUP
   if [ "$RESERVED" = 1 ]; then finish_reservation; fi
   exit "$rc"
}

# --resume on a slug whose runner is still alive: every live step is waited for BEFORE any
# requested step starts (two steps must never share the worktree). A live step that is not
# requested is reported as an extra "<step> (inherited)" row; a requested one is reused later.
wait_inherited() {
   local live step rc head start end
   live=$(remote_bash "$(live_steps_script)") || die "could not list the live steps of $SLUG on $HOST (ssh failure or slug lock busy, see above)"
   for step in $live; do
      echo "remote-gate: $step is still running on $HOST from an earlier run; waiting before any step starts" >&2
      wait_done "$step"
      if [[ " ${REQ_NAMES[*]} " == *" $step "* ]]; then continue; fi
      if [ "$QSTATE" = lost ]; then
         record "$step (inherited)" "lost" "-" "-"
      else
         read -r _ rc head start end _ <<<"$QSTATE"
         record_result "$step (inherited)" "$rc" "$head" "$start" "$end"
      fi
   done
}

print_table() {
   printf '%-24s | %4s | %8s | %-22s | %s\n' step RC duration host "tested HEAD"
   local i
   for i in "${!R_STEP[@]}"; do
      printf '%-24s | %4s | %8s | %-22s | %s\n' "${R_STEP[$i]}" "${R_RC[$i]}" "${R_DUR[$i]}" "$HOST" "${R_HEAD[$i]}"
   done
   for i in "${!REQ_NAMES[@]}"; do
      case "${REQ_ARGS[$i]}" in
         *PRE_REVIEW_ALLOW=*)
            echo "waiver: ${REQ_NAMES[$i]} ${REQ_ARGS[$i]} (human decision, passed explicitly)" ;;
      esac
   done
}

# ---------------------------------------------------------------------------
# Push, plan
# ---------------------------------------------------------------------------
print_plan() {
   local i
   echo "remote-gate: DRY RUN (no ssh, no push, no remote change)"
   echo "host:          $HOST"
   echo "commit:        $SHA ($MODE: $BRANCH)"
   echo "resume:        $([ "$RESUME" = 1 ] && echo yes || echo no)"
   echo "push:          main ($MAIN_SHA) -> $URL refs/heads/main (fast-forward only)"
   echo "               $SHA -> $URL refs/heads/$BRANCH (forced)"
   echo "shared clone:  ~/workspaces/$SHARED_NAME: detached -> fetch origin main:main; on main -> pull --ff-only"
   echo "worktree:      ~/workspaces/aclida-$SLUG at ${SHA:0:12} (created, or reused with reset --hard)"
   case " ${REQ_NAMES[*]} " in
      *" prove "*) seed_note="no .proof-cache seed (prove requested: it proves cold)" ;;
      *) seed_note=".proof-cache seeded when absent" ;;
   esac
   echo "lock files:    none copied (alire.lock is untracked and stale; each crate resolves its own); $seed_note"
   echo "environment:   each step runs with COLORFGBG unset; REMOTE_GATE_STATE=~/remote-gate/$SLUG (scratch files go there)"
   echo "shared lock:   $SHARED_LOCK held for the whole host preparation (waits ${LOCK_WAIT}s)"
   echo "reservation:   ~/remote-gate/$SLUG/.owner, refused while a runner of the slug is alive on the host, or another run heartbeats (TTL ${RESERVE_TTL}s)"
   echo "siblings (read-only check against the commit's tools/ci/siblings.txt, mismatch = exit 3):"
   for i in "${!PIN_NAMES[@]}"; do
      printf '  %-14s %s\n' "${PIN_NAMES[$i]}" "${PIN_SHAS[$i]}"
   done
   echo "steps (in order, cwd = worktree, logs ~/remote-gate/$SLUG/<step>.{log,rc,meta}):"
   for i in "${!REQ_NAMES[@]}"; do
      printf '  %-14s heavy=%-3s %s\n' "${REQ_NAMES[$i]}" "${REQ_HEAVY[$i]}" "${REQ_CMDS[$i]}"
   done
}

PIN_NAMES=()
PIN_SHAS=()
load_pins() {
   local text name _remote pin
   text=$(git -C "$ROOT" show "$SHA:tools/ci/siblings.txt") || die "commit $SHA has no tools/ci/siblings.txt"
   while IFS='|' read -r name _remote pin; do
      case "$name" in ''|'#'*) continue ;; esac
      [[ "$name" =~ ^[A-Za-z0-9_.-]+$ ]] || die "siblings.txt: bad sibling name '$name'"
      [[ "$pin" =~ ^[0-9a-f]{40}$ ]] || die "siblings.txt: bad pin for $name: '$pin'"
      PIN_NAMES+=("$name")
      PIN_SHAS+=("$pin")
   done <<<"$text"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
DRY_RUN=0
RESUME=0
DETACH=0
EXPECT_SHA=""
FWD_ARGS=()
HOST=""
REF=""
ROOT=""
SHA=""
MAIN_SHA=""
MODE=""
BRANCH=""
SLUG=""
URL=""
ARG_STEPS=()

main() {
   while [ $# -gt 0 ]; do
      case "$1" in
         --dry-run) DRY_RUN=1; FWD_ARGS+=("$1") ;;
         --resume) RESUME=1; FWD_ARGS+=("$1") ;;
         --detach) DETACH=1 ;;
         --expect-sha) [ $# -ge 2 ] || die_usage "--expect-sha needs a commit id"; EXPECT_SHA=$2; shift ;;
         -h|--help) load_step_table; print_help; exit 0 ;;
         -*) die_usage "unknown option '$1' (see --help)" ;;
         *) break ;;
      esac
      shift
   done
   FWD_ARGS+=("$@")
   [ "$DETACH" = 0 ] || [ "$DRY_RUN" = 0 ] || die_usage "--detach cannot be combined with --dry-run"
   if [ -n "$EXPECT_SHA" ]; then
      [[ "$EXPECT_SHA" =~ ^[0-9a-f]{40}$ ]] || die_usage "--expect-sha must be a full commit id, got '$EXPECT_SHA'"
      { [ "$DETACH" = 0 ] && [ "$DRY_RUN" = 0 ]; } \
         || die_usage "--expect-sha is internal to the detached pilot: not with --detach or --dry-run"
   fi
   [ $# -ge 3 ] || die_usage "usage: tools/remote_gate.sh [--dry-run] [--resume] <user@host> <branch|commit> <step>... (see --help)"
   HOST=$1
   REF=$2
   shift 2
   ARG_STEPS=("$@")

   [[ "$HOST" =~ ^[A-Za-z0-9._-]+@[A-Za-z0-9._-]+$ ]] || die_usage "host must be user@host, got '$HOST'"

   load_step_table
   RUN_ID="$(date +%s)-$$-$RANDOM"
   local tok
   local -a tokens=()
   for tok in "$@"; do
      if [[ -n ${P_STEPS[$tok]+x} ]]; then
         [ $# -eq 1 ] || die_usage "$tok is a preset: give it alone, not with other steps"
         # shellcheck disable=SC2206 # word splitting is the point: the preset lists step names
         tokens+=(${P_STEPS[$tok]})
      else
         tokens+=("$tok")
      fi
   done
   for tok in "${tokens[@]}"; do parse_request "$tok"; done

   ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die_usage "run from inside the Aclida checkout"
   if git -C "$ROOT" show-ref --verify --quiet "refs/heads/$REF"; then
      MODE=branch
      BRANCH=$REF
      SHA=$(git -C "$ROOT" rev-parse --verify "refs/heads/$REF^{commit}")
   else
      SHA=$(git -C "$ROOT" rev-parse --verify -q "$REF^{commit}") \
         || die_usage "'$REF' is neither a local branch nor a commit"
      MODE=commit
      BRANCH="remote-gate/${SHA:0:12}"
   fi
   # A detached pilot pins the commit its launch resolved (--expect-sha): a moved ref is refused, nothing pushed.
   if [ -n "$EXPECT_SHA" ] && [ "$EXPECT_SHA" != "$SHA" ]; then
      die "ref '$REF' moved since the detached launch: launched at ${EXPECT_SHA:0:12}, now ${SHA:0:12}"
   fi
   SLUG=$(printf '%s' "$BRANCH" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')
   [ -n "$SLUG" ] || die_usage "cannot derive a host directory name from '$BRANCH'"
   MAIN_SHA=$(git -C "$ROOT" rev-parse --verify -q "refs/heads/main^{commit}") \
      || die_usage "no local main branch to publish"
   URL="ssh://$HOST/~/git/aclida-next.git"
   load_pins

   # Detached: everything above is local validation. The pilot runs this script again without --detach,
   # with the same arguments; the commit it must run is frozen by the pilot's --expect-sha.
   if [ "$DETACH" = 1 ]; then
      if ! python3 "$HERE/gate_detach.py" launch --kind remote --script "$HERE/remote_gate.sh" \
         --cwd "$ROOT" --sha "$SHA" -- "${FWD_ARGS[@]}"; then
         echo "remote-gate: the detached run did not start (see above)" >&2
         exit 1
      fi
      exit 0
   fi

   if [ "$DRY_RUN" = 1 ]; then
      print_plan
      exit 0
   fi

   export GIT_SSH_COMMAND="$SSH_BIN ${SSH_OPTS[*]}"

   # 1. push
   remote_bash "$(ensure_bare_script)" >&2 || die "ssh to $HOST failed while preparing the bare repo"
   git -C "$ROOT" push -q "$URL" "$MAIN_SHA:refs/heads/main" \
      || die "push of main to $URL was rejected (host main is not an ancestor of local main?)"
   git -C "$ROOT" push -q --force "$URL" "$SHA:refs/heads/$BRANCH" \
      || die "push of ${SHA:0:12} to refs/heads/$BRANCH failed"
   echo "remote-gate: pushed main and $BRANCH ($SHA) to $URL" >&2

   # 2. host preparation (ff, siblings, worktree)
   remote_bash "$(prepare_script)" >&2 || die "host preparation failed on $HOST (see the message above)"
   # From here on the slug is reserved. Whatever ends this run (Ctrl-C, ssh exhausted, error), the
   # trap releases it only if no step of the slug is still running on the host.
   RESERVED=1
   trap on_exit EXIT
   trap 'exit 130' INT
   trap 'exit 143' TERM
   trap 'exit 129' HUP

   # 3. steps, one after another (after the live steps of an earlier run, with --resume)
   local i
   if [ "$RESUME" = 1 ]; then wait_inherited; fi
   for i in "${!REQ_NAMES[@]}"; do
      run_step "${REQ_NAMES[$i]}" "${REQ_CMDS[$i]}" "${REQ_HEAVY[$i]}"
   done

   # 4. report
   print_table
   finish_reservation
   local failed=0
   for i in "${!R_STEP[@]}"; do
      [ "${R_RC[$i]}" = 0 ] || failed=$((failed + 1))
   done
   if [ "$failed" -gt 0 ]; then
      echo "remote-gate: $failed of ${#R_STEP[@]} step(s) failed" >&2
      exit 1
   fi
   echo "remote-gate: all ${#R_STEP[@]} step(s) passed" >&2
}

main "$@"
