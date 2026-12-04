#!/usr/bin/env bash
# local_gate.sh - run the gate steps on this machine, with the step table of remote_gate.sh.
#
#   tools/local_gate.sh [--dry-run] <step>...      a preset (closing) is given alone
#   tools/local_gate.sh --help
#
# The steps come from tools/gate_steps.txt, the table remote_gate.sh reads too, so the local and
# the remote closing lines are the same list. What differs is only where a step runs:
#
#   - in this checkout (the repository of the script), which must have no uncommitted tracked
#     change: the tested HEAD is the code that ran;
#   - each step is a separate runner script, started in a new session by tools/run_detached.py
#     (portable: Linux and macOS) with stdin </dev/null, so it has no terminal; COLORFGBG is unset
#     in its environment (the libs/style tests read it, see AGENTS.md);
#   - heavy steps run under flock $REMOTE_GATE_HEAVY_LOCK (default /tmp/aclida-heavy.lock), the
#     lock the remote heavy jobs of this machine share; without flock the run is refused before
#     its first step (exit 2), it does not run the heavy steps unlocked;
#   - the scratch files of a step go to its state dir (REMOTE_GATE_STATE), outside the checkout;
#   - per step, in the state dir: <step>.log, <step>.rc, <step>.meta (start, end, head).
#
# The state dir is ${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}/<branch or detached-sha>.
# A step runs in turn; a failing step is recorded and the next one runs. Then the table:
#   step | RC | duration | host | tested HEAD
#
# Exit codes
#   0  every step RC 0
#   1  a step failed
#   2  usage: unknown step, preset with another step, dirty checkout, not in a git checkout,
#      python3 or (for a heavy step) flock missing
#
# Environment (test and ops overrides)
#   LOCAL_GATE_STATE           state base directory (see above)
#   REMOTE_GATE_HEAVY_LOCK     heavy lock file (default /tmp/aclida-heavy.lock)
#   REMOTE_GATE_STEP_TABLE     TEST ONLY: a step table replacing tools/gate_steps.txt (shared with
#                              remote_gate.sh)
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
GATE_STEPS_FILE=$SCRIPT_DIR/gate_steps.txt
HEAVY_LOCK=${REMOTE_GATE_HEAVY_LOCK:-/tmp/aclida-heavy.lock}
STATE_BASE=${LOCAL_GATE_STATE:-$HOME/.cache/aclida-local-gate}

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

steps (heavy steps run under flock $HEAVY_LOCK):
EOF
   local name
   for name in "${ALL_STEPS[@]}"; do
      printf '  %-24s heavy=%-3s %s\n' "$name" "${T_HEAVY[$name]}" "${T_CMD[$name]}"
   done
   echo
   echo "presets (give a preset alone):"
   local p
   for p in "${PRESET_NAMES[@]}"; do
      echo "  $p  ${P_STEPS[$p]}"
   done
}

ROOT=""
DRY_RUN=0
REQ_NAMES=()
REQ_CMDS=()
REQ_HEAVY=()

# Validates one request (step or step:ARGNAME=value) and appends it to the request arrays.
parse_request() {
   local tok=$1 name arg="" value cmd
   name=${tok%%:*}
   if [ "$name" != "$tok" ]; then arg=${tok#*:}; fi
   [[ -n ${T_CMD[$name]+x} ]] || die_usage "unknown step '$name' (allowed: ${ALL_STEPS[*]})"
   cmd=${T_CMD[$name]}
   if [ -n "$arg" ]; then
      [ -n "${T_ARG[$name]}" ] || die_usage "step '$name' takes no argument"
      [[ "$arg" == "${T_ARG[$name]}="* ]] || die_usage "step '$name': argument must be ${T_ARG[$name]}=<ref>, got '$arg'"
      value=${arg#"${T_ARG[$name]}="}
      [[ "$value" =~ ^[A-Za-z0-9._/-]+$ ]] || die_usage "step '$name': invalid ${T_ARG[$name]} value '$value'"
      cmd="$cmd ${T_ARG[$name]}=$value"
   fi
   local existing
   for existing in "${REQ_NAMES[@]}"; do
      [ "$existing" != "$name" ] || die_usage "step '$name' requested twice"
   done
   REQ_NAMES+=("$name")
   REQ_CMDS+=("$cmd")
   REQ_HEAVY+=("${T_HEAVY[$name]}")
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

# Writes the runner of one step: the environment rules, then the command.
write_runner() { # $1: step  $2: command  $3: heavy  $4: file
   {
      printf 'export REMOTE_GATE_STATE=%q REMOTE_GATE_STEP=%q\n' "$STATE" "$1"
      printf 'unset COLORFGBG\n'
      printf 'cd %q || exit 125\n' "$ROOT"
      printf 'CMD=%q\n' "$2"
      if [ "$3" = yes ]; then
         printf 'flock %q bash -c "$CMD"\n' "$HEAVY_LOCK"
      else
         printf 'bash -c "$CMD"\n'
      fi
   } >"$4"
}

run_step() { # $1: step  $2: command  $3: heavy
   local step=$1 cmd=$2 heavy=$3 runner rc start end
   runner="$STATE/$step.runner"
   rm -f "$STATE/$step.rc" "$STATE/$step.meta"
   write_runner "$step" "$cmd" "$heavy" "$runner"
   printf '== %s at %s\n' "$step" "$HEAD_SHA" >"$STATE/$step.log"
   start=$(date +%s)
   set +e
   # A new POSIX session, portable (Linux and macOS): run_detached.py, not setsid(1), which macOS
   # lacks. The step is the session leader, has no controlling terminal, and its status is exact.
   python3 "$SCRIPT_DIR/run_detached.py" -- bash "$runner" </dev/null >>"$STATE/$step.log" 2>&1
   rc=$?
   set -e
   end=$(date +%s)
   printf 'start=%s\nend=%s\nhead=%s\n' "$start" "$end" "$HEAD_SHA" >"$STATE/$step.meta.tmp"
   mv -f "$STATE/$step.meta.tmp" "$STATE/$step.meta"
   printf '%s\n' "$rc" >"$STATE/$step.rc.tmp"
   mv -f "$STATE/$step.rc.tmp" "$STATE/$step.rc"
   RUN_RC=$rc
   RUN_DUR=$((end - start))
}

main() {
   while [ $# -gt 0 ]; do
      case "$1" in
         --dry-run) DRY_RUN=1 ;;
         -h|--help) load_steps; print_help; exit 0 ;;
         -*) die_usage "unknown option '$1' (see --help)" ;;
         *) break ;;
      esac
      shift
   done
   [ $# -ge 1 ] || die_usage "usage: tools/local_gate.sh [--dry-run] <step>... (see --help)"

   ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die_usage "run from inside the Aclida checkout"
   HEAD_SHA=$(git -C "$ROOT" rev-parse HEAD)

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

   if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
      die_usage "the checkout has uncommitted tracked changes: commit them first (the tested HEAD must be the code that ran)"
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
   mkdir -p "$STATE"
   local i failed=0
   local -a R_STEP=() R_RC=() R_DUR=()
   for i in "${!REQ_NAMES[@]}"; do
      echo "local-gate: running ${REQ_NAMES[$i]}" >&2
      run_step "${REQ_NAMES[$i]}" "${REQ_CMDS[$i]}" "${REQ_HEAVY[$i]}"
      R_STEP+=("${REQ_NAMES[$i]}")
      R_RC+=("$RUN_RC")
      R_DUR+=("${RUN_DUR}s")
      [ "$RUN_RC" = 0 ] || failed=$((failed + 1))
   done

   printf '%-24s | %4s | %8s | %-22s | %s\n' step RC duration host "tested HEAD"
   for i in "${!R_STEP[@]}"; do
      printf '%-24s | %4s | %8s | %-22s | %s\n' "${R_STEP[$i]}" "${R_RC[$i]}" "${R_DUR[$i]}" local "${HEAD_SHA:0:12}"
   done
   if [ "$failed" -gt 0 ]; then
      echo "local-gate: $failed of ${#R_STEP[@]} step(s) failed (logs in $STATE)" >&2
      exit 1
   fi
   echo "local-gate: all ${#R_STEP[@]} step(s) passed (logs in $STATE)"
}

main "$@"
