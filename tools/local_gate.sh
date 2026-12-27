#!/usr/bin/env bash
# local_gate.sh - run the gate steps on this machine, with the step table of remote_gate.sh.
#
#   tools/local_gate.sh [--dry-run] <step>...      a preset (closing) is given alone
#   tools/local_gate.sh --detach <step>...         the same run, detached (see below)
#   tools/local_gate.sh --help
#
# Detached (--detach): the run starts in the background and the command returns at once (a few
# seconds) with `state=accepted run=<id>` and a `wait:` hint. Read the outcome, in bounded polls,
# with `gmake local-gate-wait RUN=<id> [WAIT_SECONDS=n]` (tools/gate_detach.py wait; no ssh). Every
# check of the foreground run that needs no launch is made first (usage, steps, arguments, clean
# checkout, python3, flock for a heavy step, state dir not held by another run): a refusal there is
# exit 2 and leaves no run state. Then tools/gate_detach.py launch starts a pilot that runs this
# script again without --detach, with the same arguments, and the commit frozen by --expect-sha
# (internal: 40 hex, read from the arguments only, never from the environment; refused with
# --detach or --dry-run). A HEAD that moved since the launch is exit 3, with no step launched.
# The state lock (flock on $STATE/.lock) is taken by the launcher before any run state exists, without
# waiting: a second run on the same state dir is refused (exit 2) while the driver lives. The pilot passes
# the descriptor on with --lock-fd N (internal, with --expect-sha only; N is checked to be this lock).
# Without flock there is no lock, in a detached run as in a foreground one.
#
# The steps come from tools/gate_steps.txt, the table remote_gate.sh reads too, so the local and
# the remote closing lines are the same list. What differs is only where a step runs:
#
#   - in this checkout (the repository of the script), which must have no uncommitted tracked
#     change: the tested HEAD is the code that ran. The one exception is an unstaged modification
#     of .serena/project.yml (rewritten by Serena): the run goes on with a warning that names it;
#     any other change refuses;
#   - each step is a separate runner script, started in a new session by tools/run_detached.py
#     (portable: Linux and macOS) with stdin </dev/null, so it has no terminal; COLORFGBG is unset
#     in its environment (the libs/style tests read it, see AGENTS.md);
#   - heavy steps run under flock $REMOTE_GATE_HEAVY_LOCK (default /tmp/aclida-heavy.lock), the
#     lock the remote heavy jobs of this machine share; without flock the run is refused before
#     its first step (exit 2), it does not run the heavy steps unlocked;
#   - the scratch files of a step go to its state dir (REMOTE_GATE_STATE), outside the checkout;
#   - per step, in the state dir: <step>.log, <step>.meta, <step>.rc, <step>.runner.
#
# Results, per launched step (the contract of AGENTS.md § Remote hosts)
#   - <step>.meta is written BEFORE the launch (start, head, command) and completed after the
#     step (end); <step>.rc holds the step's exit code, written after the .meta end.
#   - every launched step gets a .rc, written once, by the driver, when it reaps the step. A signal
#     (SIGINT, SIGTERM, SIGHUP) received by this driver while the step is alive is relayed to the
#     step's process group by tools/run_detached.py; the step is recorded with RC 128+N (130 INT,
#     143 TERM, 129 HUP) once its descendants have ended, the partial table is printed and the run
#     exits 1. A heavy step (under flock -F) keeps /tmp/aclida-heavy.lock until its last descendant
#     ends. A signal that arrives after the driver reaped the step does not change its result: the
#     driver then stops before the next step. The steps not reached are listed as "not run".
#     A SIGKILL cannot be caught: the step then has a .meta without a .rc, and the next run of the
#     same state dir reports it as "lost" (a row "<step> (lost)" when it is not requested again; a
#     note when it is requested again, which runs it anew). A lost step fails the run that reports
#     it (exit 1), as on the remote gate. A step that outlives a lost driver is not stopped: check
#     the host before rerunning. A .rc that cannot be written makes the run exit 1 ("cannot write").
#   - a refusal happens BEFORE the first launch, so it leaves no .rc and no .meta: the usage
#     errors (exit 2), a dirty checkout (exit 2), python3 missing, flock missing for a heavy
#     step, and another run holding the state dir (exit 2, when flock exists).
#
# Arguments: step:NAME=value[:NAME=value...] (pre-review only, see tools/gate_steps.txt)
#   pre-review:BASE=<ref>               the base of the pre-review gate
#   pre-review:PRE_REVIEW_ALLOW=<list>  a human waiver of pre_review.sh categories. The list is
#                                       comma-separated uppercase categories (MASKING,OTHER); the
#                                       step receives it as PRE_REVIEW_ALLOW='MASKING OTHER' (the
#                                       space-separated form pre_review.sh reads). It is passed on
#                                       the command line of the step, shown in the .runner and .meta
#                                       files and in the table as a "waiver" line. It is NOT taken
#                                       from this shell's environment: an exported PRE_REVIEW_ALLOW
#                                       is unset in the step's runner and never reaches the step.
#
# The state dir is ${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}/<branch or detached-sha>.
# A step runs in turn; a failing step is recorded and the next one runs. Then the table:
#   step | RC | duration | host | tested HEAD
# followed by one "waiver" line per waived argument.
#
# Exit codes
#   0  every step RC 0
#   1  a step of this run failed or was interrupted (its .rc is 128+N), a step "lost" by an earlier
#      run is listed in the table (its .rc never came: the run fails until it is run again), or a
#      state file could not be written
#   2  usage: unknown step or argument, invalid value, preset with another step, dirty checkout,
#      not in a git checkout, python3 or (for a heavy step) flock missing, state dir in use,
#      --detach with --dry-run, --expect-sha malformed or with --detach / --dry-run
#   3  HEAD moved since the detached launch (--expect-sha given: the pilot of a --detach run only)
#
# Environment (test and ops overrides)
#   LOCAL_GATE_STATE           state base directory (see above)
#   REMOTE_GATE_HEAVY_LOCK     heavy lock file (default /tmp/aclida-heavy.lock)
#   LOCAL_GATE_TEST_HOOKS      must be 1 for the TEST ONLY hooks below to be honoured. Without it
#                              they are unset at start, with a WARNING, and the run is normal.
#   REMOTE_GATE_STEP_TABLE     TEST ONLY (needs LOCAL_GATE_TEST_HOOKS=1): a step table replacing
#                              tools/gate_steps.txt (shared with remote_gate.sh)
#   LOCAL_GATE_TEST_SIGNAL_AFTER_REAP  TEST ONLY (needs LOCAL_GATE_TEST_HOOKS=1): a signal name (TERM...)
#                              the driver sends to itself right after it reaps a step, before the
#                              step's result is recorded
#   RUN_DETACHED_GRACE_SECONDS TEST ONLY (needs RUN_DETACHED_TEST_HOOKS=1, see tools/run_detached.py):
#                              grace delay before SIGKILL (default 10)
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
GATE_STEPS_FILE=$SCRIPT_DIR/gate_steps.txt
HEAVY_LOCK=${REMOTE_GATE_HEAVY_LOCK:-/tmp/aclida-heavy.lock}
STATE_BASE=${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}

# Test hooks are honoured only with the explicit opt-in: a variable inherited from the environment
# must not change a normal run. Without LOCAL_GATE_TEST_HOOKS=1 they are unset here, and say so.
if [ "${LOCAL_GATE_TEST_HOOKS:-}" != 1 ]; then
   for hook in REMOTE_GATE_STEP_TABLE LOCAL_GATE_TEST_SIGNAL_AFTER_REAP; do
      if [ -n "${!hook:-}" ]; then
         echo "local-gate: WARNING: $hook ignored (a test hook: needs LOCAL_GATE_TEST_HOOKS=1)" >&2
         unset "$hook"
      fi
   done
fi

die_usage() { echo "local-gate: $*" >&2; exit 2; }

declare -A T_HEAVY=() T_ARG=() T_CMD=() P_STEPS=()
ALL_STEPS=()
PRESET_NAMES=()

load_steps() {
   local table line name heavy argname cmd rest p
   if [ -n "${REMOTE_GATE_STEP_TABLE:-}" ]; then
      [ -r "$REMOTE_GATE_STEP_TABLE" ] || die_usage "REMOTE_GATE_STEP_TABLE: cannot read $REMOTE_GATE_STEP_TABLE"
      echo "local-gate: WARNING: step table overridden by REMOTE_GATE_STEP_TABLE (test only)" >&2
      table=$(cat -- "$REMOTE_GATE_STEP_TABLE")
   else
      [ -r "$GATE_STEPS_FILE" ] || die_usage "cannot read the step table $GATE_STEPS_FILE"
      table=$(cat -- "$GATE_STEPS_FILE")
   fi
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
usage: tools/local_gate.sh [--dry-run] <step>...

Runs the gate steps on this machine, in this checkout (see the head of tools/local_gate.sh).
An argument is given as step:NAME=value[:NAME=value...] (see the head of the script).

steps (heavy steps run under flock $HEAVY_LOCK):
EOF
   local name
   for name in "${ALL_STEPS[@]}"; do
      printf '  %-24s heavy=%-3s %s\n' "$name" "${T_HEAVY[$name]}" "${T_CMD[$name]}"
   done
   echo
   echo "--detach: start the run in the background; it returns at once with state=accepted run=<id>."
   echo "          Read it with: gmake local-gate-wait RUN=<id> [WAIT_SECONDS=n]"
   echo
   echo "presets (give a preset alone):"
   local p
   for p in "${PRESET_NAMES[@]}"; do
      echo "  $p  ${P_STEPS[$p]}"
   done
}

ROOT=""
DRY_RUN=0
DETACH=0
EXPECT_SHA=""      # internal (--expect-sha, the pilot of a --detach run): the commit the launch froze
LOCK_FD=""         # internal (--lock-fd, with --expect-sha): the state lock descriptor the launcher took
REQ_NAMES=()
REQ_CMDS=()
REQ_HEAVY=()
REQ_ARGS=()
WRITE_FAILED=0
RUN_CMD=""
RUN_START=0
RUN_PID=""
STOP_SIG=""        # name of the first signal received by the driver (INT, TERM, HUP), empty when none
STOP_NUM=0         # its number
INTERRUPT_RC=""    # RC forced on the step in progress (128+N) when the signal reached it alive
INTERRUPTED=""     # the step whose RC was forced by a signal
NOT_RUN_FROM=0     # index of the first request whose step has not been recorded
R_STEP=()
R_RC=()
R_DUR=()
R_HEAD=()

# Validates one request (step, or step:NAME=value[:NAME=value...]) and appends it to the request arrays.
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

print_plan() {
   local i
   echo "local-gate: DRY RUN (no step runs)"
   echo "checkout:      $ROOT"
   echo "tested HEAD:   $HEAD_SHA"
   echo "state dir:     $STATE"
   echo "heavy lock:    $HEAVY_LOCK"
   echo "steps (in order):"
   for i in "${!REQ_NAMES[@]}"; do
      printf '  %-24s heavy=%-3s %s\n' "${REQ_NAMES[$i]}" "${REQ_HEAVY[$i]}" "${REQ_CMDS[$i]}"
   done
}

# Writes the runner of one step: the environment rules, then the command. The command replaces the
# runner (exec), so a signal relayed by run_detached.py reaches the command itself, not a waiting bash.
write_runner() { # $1: step  $2: command  $3: heavy  $4: file
   {
      # The slug is the name of the state dir (STATE = STATE_BASE/slug): prove_cold checks the two agree.
      printf 'export REMOTE_GATE_STATE=%q REMOTE_GATE_SLUG=%q REMOTE_GATE_STEP=%q\n' "$STATE" "${STATE##*/}" "$1"
      # A colour hint would change the style tests; PRE_REVIEW_ALLOW reaches a step only as a request
      # argument (the environment of the caller is never forwarded).
      printf 'unset COLORFGBG PRE_REVIEW_ALLOW\n'
      printf 'cd %q || exit 125\n' "$ROOT"
      printf 'CMD=%q\n' "$2"
      # shellcheck disable=SC2016 # the single quotes are intended: the runner expands $CMD itself
      if [ "$3" = yes ]; then
         # -F (--no-fork): flock execs the command, so the lock fd is held by the command and its
         # descendants (released only when the last one ends) and a signal reaches the command itself.
         printf 'exec flock -F %q bash -c "$CMD"\n' "$HEAVY_LOCK"
      else
         printf 'exec bash -c "$CMD"\n'
      fi
   } >"$4"
}

# Writes one state file (tmp + mv: a reader never sees half a file). A failure is printed and makes
# the run exit 1 at the end: a result is never lost silently.
put_state() { # $1: file  $2: content (one line, a newline is added)
   if printf '%s\n' "$2" >"$1.tmp" && mv -f "$1.tmp" "$1"; then
      return 0
   fi
   rm -f "$1.tmp"
   echo "local-gate: cannot write $1" >&2
   WRITE_FAILED=1
   return 1
}

# Prints the value of KEY in a key=value file, nothing when absent.
meta_value() { # $1: file  $2: key
   local line
   while IFS= read -r line; do
      case "$line" in
         "$2="*) printf '%s' "${line#"$2="}"; return 0 ;;
      esac
   done <"$1"
   return 0
}

record_row() { # step rc duration head
   R_STEP+=("$1")
   R_RC+=("$2")
   R_DUR+=("$3")
   R_HEAD+=("$4")
}

print_table() {
   local i
   printf '%-24s | %4s | %8s | %-22s | %s\n' step RC duration host "tested HEAD"
   for i in "${!R_STEP[@]}"; do
      printf '%-24s | %4s | %8s | %-22s | %s\n' "${R_STEP[$i]}" "${R_RC[$i]}" "${R_DUR[$i]}" local "${R_HEAD[$i]}"
   done
   for i in "${!REQ_NAMES[@]}"; do
      case "${REQ_ARGS[$i]}" in
         *PRE_REVIEW_ALLOW=*)
            echo "waiver: ${REQ_NAMES[$i]} ${REQ_ARGS[$i]} (human decision; passed explicitly, not from env)" ;;
      esac
   done
}

# Records the end of the running step: .meta (with its end), .rc, then its table row.
finish_step() { # $1: step  $2: rc
   local end
   end=$(date +%s)
   put_state "$STATE/$1.meta" "$(printf 'start=%s\nend=%s\nhead=%s\ncommand=%s' \
      "$RUN_START" "$end" "$HEAD_SHA" "$RUN_CMD")" || true
   put_state "$STATE/$1.rc" "$2" || true
   record_row "$1" "$2" "$((end - RUN_START))s" "${HEAD_SHA:0:12}"
}

# Runs one step in its own session and records it, once. The driver reaps the step in the wait loop;
# the result is acquired at that point, and finish_step is the only writer of its .meta, .rc and row.
# While the step is alive, a signal is relayed to it (on_signal) and its RC is forced to 128+N. A
# signal that arrives once the step is reaped does not change the result (the main loop then stops).
run_step() { # $1: step  $2: command  $3: heavy
   local step=$1 cmd=$2 heavy=$3 runner rc
   runner="$STATE/$step.runner"
   rm -f "$STATE/$step.rc" "$STATE/$step.meta"
   write_runner "$step" "$cmd" "$heavy" "$runner"
   printf '== %s at %s\n' "$step" "$HEAD_SHA" >"$STATE/$step.log"
   RUN_CMD=$cmd
   RUN_START=$(date +%s)
   INTERRUPT_RC=""
   # The start record comes before the launch: a driver killed after it leaves a .meta without a .rc.
   if ! put_state "$STATE/$step.meta" "$(printf 'start=%s\nhead=%s\ncommand=%s' \
      "$RUN_START" "$HEAD_SHA" "$cmd")"; then
      echo "local-gate: step $step not started (its start record cannot be written)" >&2
      exit 1
   fi
   # A new POSIX session, portable (Linux and macOS): run_detached.py, not setsid(1), which macOS
   # lacks. The step is the session leader, has no controlling terminal, and its status is exact.
   # Started in the background so that the driver can receive a signal while it waits.
   set +e
   python3 "$SCRIPT_DIR/run_detached.py" -- bash "$runner" </dev/null >>"$STATE/$step.log" 2>&1 9>&- &
   RUN_PID=$!
   if [ -n "$STOP_SIG" ]; then
      # a signal that came before RUN_PID was set is relayed now
      INTERRUPT_RC=$((128 + STOP_NUM))
      kill -"$STOP_SIG" "$RUN_PID" 2>/dev/null || true
   fi
   # wait returns early when a trapped signal arrives: the step is reaped only once kill -0 fails
   while :; do
      wait "$RUN_PID"
      rc=$?
      kill -0 "$RUN_PID" 2>/dev/null || break
   done
   set -e
   # TEST ONLY: a signal sent here lands after the reap and before RUN_PID is reset
   [ -z "${LOCAL_GATE_TEST_SIGNAL_AFTER_REAP:-}" ] || kill -"$LOCAL_GATE_TEST_SIGNAL_AFTER_REAP" $$
   RUN_PID=""
   if [ -n "$INTERRUPT_RC" ]; then
      rc=$INTERRUPT_RC
      INTERRUPTED=$step
   fi
   finish_step "$step" "$rc"
}

# Signal (INT, TERM, HUP): recorded, and relayed to the step while it is alive (its RC is then
# forced to 128+N by run_step). Writes no result itself: the main loop reports the interruption.
on_signal() { # $1: name (INT, TERM, HUP)  $2: number
   STOP_SIG=$1
   STOP_NUM=$2
   if [ -n "$RUN_PID" ] && kill -0 "$RUN_PID" 2>/dev/null; then
      INTERRUPT_RC=$((128 + $2))
      kill -"$1" "$RUN_PID" 2>/dev/null || true
   fi
}

main() {
   while [ $# -gt 0 ]; do
      case "$1" in
         --dry-run) DRY_RUN=1 ;;
         --detach) DETACH=1 ;;
         --expect-sha) [ $# -ge 2 ] || die_usage "--expect-sha needs a commit id"; EXPECT_SHA=$2; shift ;;
         --lock-fd) [ $# -ge 2 ] || die_usage "--lock-fd needs a descriptor number"; LOCK_FD=$2; shift ;;
         -h|--help) load_steps; print_help; exit 0 ;;
         -*) die_usage "unknown option '$1' (see --help)" ;;
         *) break ;;
      esac
      shift
   done
   [ "$DETACH" = 0 ] || [ "$DRY_RUN" = 0 ] || die_usage "--detach cannot be combined with --dry-run"
   if [ -n "$EXPECT_SHA" ]; then
      [[ "$EXPECT_SHA" =~ ^[0-9a-f]{40}$ ]] || die_usage "--expect-sha must be a full commit id, got '$EXPECT_SHA'"
      { [ "$DETACH" = 0 ] && [ "$DRY_RUN" = 0 ]; } \
         || die_usage "--expect-sha is internal to the detached pilot: not with --detach or --dry-run"
   fi
   if [ -n "$LOCK_FD" ]; then
      # Internal, with the pilot's --expect-sha only: the state lock descriptor the launcher took.
      [ -n "$EXPECT_SHA" ] && [ "$DETACH" = 0 ] && [ "$DRY_RUN" = 0 ] \
         || die_usage "--lock-fd is internal to the detached pilot: with --expect-sha, not with --detach or --dry-run"
      [[ "$LOCK_FD" =~ ^[0-9]+$ ]] && [ "$LOCK_FD" -ge 3 ] \
         || die_usage "--lock-fd must be a descriptor number of 3 or more, got '$LOCK_FD'"
   fi
   [ $# -ge 1 ] || die_usage "usage: tools/local_gate.sh [--dry-run] <step>... (see --help)"
   FWD_ARGS=("$@")

   ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die_usage "run from inside the Aclida checkout"
   HEAD_SHA=$(git -C "$ROOT" rev-parse HEAD)
   # The pilot of a --detach run: the commit it runs is the one the launch froze (a moved HEAD is refused).
   if [ -n "$EXPECT_SHA" ] && [ "$EXPECT_SHA" != "$HEAD_SHA" ]; then
      echo "local-gate: HEAD moved since the detached launch: launched at ${EXPECT_SHA:0:12}, now ${HEAD_SHA:0:12}" >&2
      exit 3
   fi

   load_steps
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

   local branch slug
   branch=$(git -C "$ROOT" symbolic-ref -q --short HEAD) || branch="detached-${HEAD_SHA:0:12}"
   slug=$(printf '%s' "$branch" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')
   [ -n "$slug" ] || die_usage "cannot derive a state directory name from '$branch'"
   STATE="$STATE_BASE/$slug"

   if [ "$DRY_RUN" = 1 ]; then
      print_plan
      exit 0
   fi

   # Serena rewrites the tracked .serena/project.yml during its sessions (A-TG-4). Its unstaged
   # modification alone is tolerated and reported: no step reads that file. Any other change refuses.
   local serena=.serena/project.yml dirty dirty_other
   dirty=$(git -C "$ROOT" status --porcelain --untracked-files=no)
   dirty_other=$(printf '%s\n' "$dirty" | grep -v -x -F -e " M $serena" -e "" || true)
   if [ -n "$dirty_other" ]; then
      die_usage "the checkout has uncommitted tracked changes: commit them first (the tested HEAD must be the code that ran)"
   fi
   if [ -n "$dirty" ]; then
      echo "local-gate: WARNING: $serena is modified in the checkout (tracked, rewritten by Serena);" \
         "no gate step reads it, the run goes on" >&2
   fi
   # The tools a run needs before the first step: python3 starts each step (run_detached.py), and
   # flock serialises the heavy steps. Without flock (macOS, unless util-linux is installed) a heavy
   # step is refused, not run unlocked.
   command -v python3 >/dev/null 2>&1 || die_usage "python3 not found (it starts each step through tools/run_detached.py)"
   local k
   for k in "${!REQ_NAMES[@]}"; do
      if [ "${REQ_HEAVY[$k]}" = yes ] && ! command -v flock >/dev/null 2>&1; then
         die_usage "flock not found: heavy step ${REQ_NAMES[$k]} runs under flock $HEAVY_LOCK (macOS: brew install flock); refusing to run it unlocked"
      fi
   done
   if [ "$DETACH" = 1 ]; then
      [[ "$STATE" = /* ]] || die_usage "--detach needs an absolute state dir (LOCAL_GATE_STATE='$STATE_BASE')"
      # The launcher takes the state lock itself, without waiting, before any run state exists (a
      # refusal is exit 2 from it): the lock passes to the pilot and its driver, so there is no window
      # between a check and the run. Without flock there is no lock, as in a foreground run.
      # The pilot runs this script with the same steps; --expect-sha freezes the commit (see the head).
      launch_rc=0
      if command -v flock >/dev/null 2>&1; then
         python3 "$SCRIPT_DIR/gate_detach.py" launch --kind local --script "$SCRIPT_DIR/local_gate.sh" \
            --cwd "$ROOT" --sha "$HEAD_SHA" --state "$STATE" --lock "$STATE/.lock" -- "${FWD_ARGS[@]}" \
            || launch_rc=$?
      else
         python3 "$SCRIPT_DIR/gate_detach.py" launch --kind local --script "$SCRIPT_DIR/local_gate.sh" \
            --cwd "$ROOT" --sha "$HEAD_SHA" --state "$STATE" -- "${FWD_ARGS[@]}" || launch_rc=$?
      fi
      if [ "$launch_rc" -eq 2 ]; then
         exit 2
      elif [ "$launch_rc" -ne 0 ]; then
         echo "local-gate: the detached run did not start (see above)" >&2
         exit 1
      fi
      exit 0
   fi
   mkdir -p "$STATE"
   if [ -n "$LOCK_FD" ]; then
      # The pilot of a detached run: the launcher took the state lock and passed its descriptor. It must
      # be open, and be the lock of this state dir (checked where /proc shows descriptors).
      (: >&"$LOCK_FD") 2>/dev/null || die_usage "--lock-fd $LOCK_FD is not an open descriptor"
      if [ -d "/proc/$$/fd" ]; then
         want="$(cd "$STATE" && pwd -P)/.lock"
         [ "$(readlink "/proc/$$/fd/$LOCK_FD")" = "$want" ] || die_usage "--lock-fd $LOCK_FD is not the lock $want"
      fi
      # The lock stays on fd 9, as a foreground run holds it: the passed copy is moved there and closed.
      exec 9>&"$LOCK_FD"
      eval "exec $LOCK_FD>&-"
   # One run per state dir when flock exists: a second run would read the first one's steps as lost.
   elif command -v flock >/dev/null 2>&1; then
      exec 9>"$STATE/.lock"
      flock -n 9 || die_usage "another local-gate run holds $STATE/.lock: wait for it to end"
   fi

   # Steps left by an earlier run that died after its start record (SIGKILL): reported as lost.
   local meta name requested r lost_head
   for meta in "$STATE"/*.meta; do
      [ -e "$meta" ] || continue
      name=${meta##*/}
      name=${name%.meta}
      [ -e "$STATE/$name.rc" ] && continue
      requested=0
      for r in "${REQ_NAMES[@]}"; do
         [ "$r" = "$name" ] && requested=1
      done
      if [ "$requested" = 1 ]; then
         echo "local-gate: previous run of $name was lost (no .rc); it runs again" >&2
      else
         lost_head=$(meta_value "$meta" head)
         record_row "$name (lost)" lost - "${lost_head:0:12}"
      fi
   done

   local i pending=""
   trap 'on_signal INT 2' INT
   trap 'on_signal TERM 15' TERM
   trap 'on_signal HUP 1' HUP
   for i in "${!REQ_NAMES[@]}"; do
      NOT_RUN_FROM=$i
      [ -z "$STOP_SIG" ] || break
      echo "local-gate: running ${REQ_NAMES[$i]}" >&2
      run_step "${REQ_NAMES[$i]}" "${REQ_CMDS[$i]}" "${REQ_HEAVY[$i]}"
      NOT_RUN_FROM=$((i + 1))
   done
   if [ -n "$STOP_SIG" ]; then
      if [ -n "$INTERRUPTED" ]; then
         echo "local-gate: interrupted by SIG$STOP_SIG during $INTERRUPTED (its RC is $((128 + STOP_NUM)))" >&2
      else
         echo "local-gate: interrupted by SIG$STOP_SIG between two steps" >&2
      fi
      for ((i = NOT_RUN_FROM; i < ${#REQ_NAMES[@]}; i++)); do
         pending+=" ${REQ_NAMES[$i]}"
      done
      [ -z "$pending" ] || echo "local-gate: not run:$pending" >&2
      print_table
      exit 1
   fi
   trap - INT TERM HUP

   print_table
   # A "(lost)" row of an earlier run is counted as a failure of this run, as on the remote gate:
   # its RC is unknown (no .rc). Running the step again clears it.
   local failed=0 lost=0
   for k in "${!R_RC[@]}"; do
      if [ "${R_RC[$k]}" = lost ]; then
         lost=$((lost + 1))
      elif [ "${R_RC[$k]}" != 0 ]; then
         failed=$((failed + 1))
      fi
   done
   if [ "$lost" != 0 ]; then
      echo "local-gate: $lost step(s) lost by an earlier run (no .rc; see the table; run them again to clear)" >&2
   fi
   if [ "$failed" -gt 0 ] || [ "$lost" -gt 0 ] || [ "$WRITE_FAILED" = 1 ]; then
      [ "$WRITE_FAILED" = 0 ] || echo "local-gate: a state file could not be written (see above)" >&2
      [ "$failed" = 0 ] || echo "local-gate: $failed of ${#REQ_NAMES[@]} step(s) failed (logs in $STATE)" >&2
      exit 1
   fi
   echo "local-gate: all ${#REQ_NAMES[@]} step(s) passed (logs in $STATE)"
}

main "$@"
