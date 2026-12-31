#!/usr/bin/env bash
# ci_plan.sh — decide what one CI run executes, from the event that started it.
#
# The workflow's `plan` job runs this once; every other job's `if:` is a single
# `contains(needs.plan.outputs.jobs, ',<id>,')`. Keeping the sets here means
# the trigger policy has one home, is readable in one screen, and can be
# exercised without `act` or a push (see the table in
# docs/guide/reference/ci-pipeline.md).
#
# Cost floor: the workflow's `plan` job runs on every triggering event, so a
# run that selects no job still bills the ~1 minute that job takes. A push that
# selects the push subset is therefore >= 6 billable minutes (plan + the five
# subset jobs, each at GitHub's 1-minute minimum; ~30 observed), an open-pull-
# request push included (same jobs as main), and a push whose last commit
# touches only ignored paths >= 1 (plan only, mode=docs-only).
#
# A push is decided by its LAST commit (SHA against its first parent), not by
# the whole push: `git diff --no-renames` of that commit, matched against
# tools/ci/paths_ignore.txt. A diff that cannot be read keeps the push subset:
# a read error never selects none.
#
# Inputs (environment):
#   EVENT           github.event_name: push | pull_request | schedule | workflow_dispatch
#   SHA             github.sha
#   DEFAULT_BRANCH  github.event.repository.default_branch
#   REF_NAME        the branch a push names (github.ref_name); ignored otherwise
#   REPO            github.repository ("owner/name")
#   INPUT_FULL      workflow_dispatch input `full` ("true"/"false"/empty)
#   INPUT_ONLY      workflow_dispatch input `only` (comma- or space-separated ids)
#   GITHUB_TOKEN    token for the read-only API calls (push/schedule only)
#   API_URL         GitHub API base (default https://api.github.com)
#   SKIP_API        1 = make no network call (local dry runs)
#
# Outputs ($GITHUB_OUTPUT when set, else `key=value` lines on stdout):
#   mode    fast | full | none | docs-only
#           none: a push with an open pull request whose last commit selects jobs
#           (jobs = the push subset, which the pull request's run duplicates), or
#           a scheduled run already green (jobs = the full set, which is what main
#           also emits there).
#           docs-only: a push whose last commit selects no job, open pull request
#           or not (jobs = empty). Decided before the open-pull-request test.
#   jobs    the dependency-closed job set, comma-delimited with sentinels:
#           ",text-io-gates,requirements,..."
#           A push whose last commit changes an e2e input (path_is_e2e_input)
#           gets the push subset plus e2e.
#   reason  one line explaining the decision
#
# Exit codes: 0 decided; 2 invalid invocation (unknown event or job id).
set -euo pipefail

EVENT="${EVENT:?EVENT is not set}"
SHA="${SHA:-}"
DEFAULT_BRANCH="${DEFAULT_BRANCH:-main}"
REF_NAME="${REF_NAME:-}"
REPO="${REPO:-}"
INPUT_FULL="${INPUT_FULL:-true}"
INPUT_ONLY="${INPUT_ONLY:-}"
API_URL="${API_URL:-https://api.github.com}"
SKIP_API="${SKIP_API:-0}"

# The push subset: what a branch push and the pre-push hook run. Dependency
# closed (build-crates needs text-io-gates; unit-tests and prove-flow need
# build-crates), so no job is skipped behind a `needs:` that did not run.
FAST_JOBS=(text-io-gates requirements build-crates unit-tests prove-flow)
# A push whose last commit changes a file the e2e step reads (path_is_e2e_input
# below) adds the e2e job to the push subset; nothing else of the full matrix.
E2E_JOB=e2e
# The full matrix: everything the release gate runs, in dependency order.
FULL_JOBS=(text-io-gates requirements build-crates unit-tests e2e
           format-check pot-check trace-check report prove-flow)

# needs_of JOB: the jobs it depends on, one per line. Empty for the roots.
needs_of () {
   case "$1" in
      text-io-gates|requirements) ;;
      build-crates) echo "text-io-gates" ;;
      unit-tests|e2e|format-check|pot-check|trace-check|report|prove-flow)
         echo "build-crates" ;;
      *) return 1 ;;
   esac
}

known_job () {
   local j
   for j in "${FULL_JOBS[@]}"; do [ "$j" = "$1" ] && return 0; done
   return 1
}

# api_get PATH: read-only GET, prints the body. Fails when the call is not
# possible or does not succeed — every caller treats failure as "no signal".
api_get () {
   # Explicit `if`s: `[ ... ] && return 1` as a function's last command makes
   # the function return 1 when the TEST fails, which is the opposite of the
   # intent (`api_get` always failed and neither skip could ever fire).
   if [ "$SKIP_API" = 1 ]; then return 1; fi
   if [ -z "${GITHUB_TOKEN:-}" ]; then return 1; fi
   curl -fsS --max-time 20 \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      -H "X-GitHub-Api-Version: 2022-11-28" \
      "$API_URL$1"
}

# An open pull request for the branch means the pull_request run owns the gate
# for that commit, so the push run is pure duplication. Any API trouble answers
# "no": that costs an extra fast run instead of a missed gate.
has_open_pull_request () {
   local branch="$1" owner body
   [ -n "$REPO" ] && [ -n "$branch" ] || return 1
   owner="${REPO%%/*}"
   body="$(api_get "/repos/$REPO/pulls?state=open&head=$owner:$branch" 2>/dev/null)" || return 1
   python3 -c 'import json,sys
data = json.load(sys.stdin)
sys.exit(0 if data else 1)' <<<"$body" 2>/dev/null
}

# The last successful scheduled run already tested this commit: nothing landed
# on the default branch since, so the scheduled run has nothing to do.
scheduled_run_already_green () {   # scheduled_run_already_green WORKFLOW_FILE
   local wf="$1" body last
   [ "$EVENT" = schedule ] || return 1
   [ -n "$SHA" ] && [ -n "$REPO" ] || return 1
   body="$(api_get "/repos/$REPO/actions/workflows/$wf/runs?event=schedule&status=success&branch=$DEFAULT_BRANCH&per_page=1" 2>/dev/null)" || return 1
   last="$(python3 -c 'import json,sys
runs = json.load(sys.stdin).get("workflow_runs") or []
print(runs[0]["head_sha"] if runs else "")' <<<"$body" 2>/dev/null)" || return 1
   [ -n "$last" ] && [ "$last" = "$SHA" ]
}

# expand_only LIST: ids from a dispatch input, closed over their needs.
# Prints them in canonical order, space-separated.
expand_only () {
   local list="$1" id dep
   local -a todo=() selected=()
   read -r -a todo <<<"${list//,/ }"
   while (( ${#todo[@]} > 0 )); do
      id="${todo[0]}"; todo=("${todo[@]:1}")
      [ -n "$id" ] || continue
      known_job "$id" || { echo "ci_plan: unknown job id '$id'" >&2; exit 2; }
      local seen=0 j
      for j in "${selected[@]+"${selected[@]}"}"; do
         [ "$j" = "$id" ] && { seen=1; break; }
      done
      (( seen )) && continue
      selected+=("$id")
      while IFS= read -r dep; do
         [ -n "$dep" ] && todo+=("$dep")
      done < <(needs_of "$id")
   done
   for id in "${FULL_JOBS[@]}"; do
      for j in "${selected[@]}"; do
         [ "$j" = "$id" ] && { printf '%s ' "$id"; break; }
      done
   done
   return 0
}

# set_jobs IDS...: canonicalise into `,a,b,` (canonical order, sentinels).
set_jobs () {
   local -a chosen=("$@") ordered=()
   local j c acc=""
   for j in "${FULL_JOBS[@]}"; do
      for c in "${chosen[@]}"; do
         [ "$c" = "$j" ] && { ordered+=("$j"); break; }
      done
   done
   for j in "${ordered[@]}"; do acc+="$j,"; done
   JOBS=",$acc"
}

# The push trigger's ignore list: tools/ci/paths_ignore.txt, next to this
# script. One pattern per line; `#` lines and blank lines are skipped. Two forms:
#   path/to/file   that exact file, relative to the repository root;
#   dir/**         any file below dir/, at any depth (dir/ itself is no file).
# Any other pattern (`*`, `?` or `[` outside a trailing `/**`, or a leading `/`)
# is refused with exit 2: this script does not implement GitHub's matcher.
PATHS_IGNORE_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/paths_ignore.txt"
IGNORE_PATTERNS=()

load_ignore_patterns () {
   local line stripped bad
   IGNORE_PATTERNS=()
   [ -r "$PATHS_IGNORE_FILE" ] || { echo "ci_plan: missing $PATHS_IGNORE_FILE" >&2; exit 2; }
   while IFS= read -r line || [ -n "$line" ]; do
      case "$line" in ''|'#'*) continue ;; esac
      stripped="${line%'/**'}"
      bad=0
      case "$line" in /*) bad=1 ;; esac
      case "$stripped" in *'*'*|*'?'*|*'['*) bad=1 ;; esac
      if [ "$bad" = 1 ]; then
         echo "ci_plan: unsupported pattern in $PATHS_IGNORE_FILE: '$line'" >&2
         exit 2
      fi
      IGNORE_PATTERNS+=("$line")
   done <"$PATHS_IGNORE_FILE"
}

# path_is_ignored FILE: 0 when a pattern of the list covers FILE.
path_is_ignored () {
   local file="$1" pattern dir
   for pattern in "${IGNORE_PATTERNS[@]+"${IGNORE_PATTERNS[@]}"}"; do
      case "$pattern" in
         *'/**')
            dir="${pattern%'/**'}"
            case "$file" in "$dir"/*) return 0 ;; esac ;;
         *)
            [ "$file" = "$pattern" ] && return 0 ;;
      esac
   done
   return 1
}

# path_is_e2e_input FILE: 0 when the e2e step (tools/run_e2e.sh and the scenarios
# it runs) reads FILE: the guide page that utf8_interop checks, and the example
# crates of libs/common (sources and scenarios). The glob also covers the
# example crates added later, without a change here.
path_is_e2e_input () {
   case "$1" in
      docs/guide/how-to/convert-text-at-the-boundary.md|libs/common/examples/*) return 0 ;;
   esac
   return 1
}

# commit_diff_paths SHA OUTFILE: NUL-separated paths that SHA changes against
# its first parent (the empty tree for a root commit), written to OUTFILE.
# Returns 1, with the cause in UNREADABLE_REASON, when that cannot be read. The
# parents come from the commit object itself, so a shallow boundary is seen as
# a missing parent, never as a root commit.
commit_diff_paths () {
   local sha="$1" out="$2" parents first base
   if [ -z "$sha" ]; then UNREADABLE_REASON="no commit SHA"; return 1; fi
   if ! git cat-file -e "$sha^{commit}" 2>/dev/null; then
      UNREADABLE_REASON="commit $sha is not in the clone"; return 1
   fi
   if ! parents="$(git cat-file -p "$sha" | sed -n 's/^parent //p')"; then
      UNREADABLE_REASON="cannot read commit $sha"; return 1
   fi
   if [ -z "$parents" ]; then
      base="$(git hash-object -t tree /dev/null)"
   else
      first="${parents%%$'\n'*}"
      if ! git cat-file -e "$first^{commit}" 2>/dev/null; then
         UNREADABLE_REASON="first parent $first of $sha is not in the clone"; return 1
      fi
      base="$first"
   fi
   if ! git diff --no-renames --name-only -z "$base" "$sha" >"$out" 2>/dev/null; then
      UNREADABLE_REASON="git diff $base $sha failed"; return 1
   fi
}

# push_paths_decision: MODE and REASON for a push that no open pull request
# covers. A last commit that changes nothing, or only ignored paths, selects
# none; any other change selects the push subset; an unreadable diff selects
# the push subset too (never none).
push_paths_decision () {
   local tmp file total=0 kept=0
   E2E_NEEDED=0
   load_ignore_patterns
   tmp="$(mktemp)"
   if ! commit_diff_paths "$SHA" "$tmp"; then
      rm -f "$tmp"
      echo "ci_plan: cannot read the last commit ($UNREADABLE_REASON); push subset kept" >&2
      MODE=fast
      REASON="push to ${REF_NAME:-a branch}: the push subset (last commit unreadable: $UNREADABLE_REASON)"
      return 0
   fi
   while IFS= read -r -d '' file; do
      total=$((total + 1))
      if ! path_is_ignored "$file"; then kept=$((kept + 1)); fi
      if path_is_e2e_input "$file"; then E2E_NEEDED=1; fi
   done <"$tmp"
   rm -f "$tmp"
   if [ "$total" -eq 0 ]; then
      MODE=docs-only
      REASON="push to ${REF_NAME:-a branch}: the last commit changes no file"
   elif [ "$kept" -eq 0 ]; then
      MODE=docs-only
      REASON="push to ${REF_NAME:-a branch}: the last commit changes only ignored paths ($total file(s))"
   else
      MODE=fast
      REASON="push to ${REF_NAME:-a branch}: the push subset"
      REASON+=" (last commit changes $kept of $total file(s) outside the ignore list)"
   fi
}

emit () {
   if [ -n "${GITHUB_OUTPUT:-}" ]; then
      printf '%s=%s\n' "$1" "$2" >>"$GITHUB_OUTPUT"
   else
      printf '%s=%s\n' "$1" "$2"
   fi
}

case "$EVENT" in
   push)
      # The last commit decides first: a last commit that selects no job selects
      # none, open pull request or not, as main's push trigger (paths-ignore) does.
      push_paths_decision
      if [ "$MODE" = docs-only ]; then
         JOBS=,
      elif [ -n "$DEFAULT_BRANCH" ] && [ "$REF_NAME" != "$DEFAULT_BRANCH" ] \
         && has_open_pull_request "$REF_NAME"; then
         MODE=none
         REASON="push to $REF_NAME: an open pull request already runs the full matrix for this commit"
         set_jobs "${FAST_JOBS[@]}"
      elif [ "${E2E_NEEDED:-0}" = 1 ]; then
         set_jobs "${FAST_JOBS[@]}" "$E2E_JOB"
         REASON+="; e2e added: the last commit changes a file the e2e step reads"
      else
         set_jobs "${FAST_JOBS[@]}"
      fi
      ;;
   pull_request)
      MODE=full
      REASON="pull request: the full matrix (every pull request runs on GitHub-hosted runners)"
      set_jobs "${FULL_JOBS[@]}"
      ;;
   schedule)
      if scheduled_run_already_green ci.yml; then
         MODE=none
         REASON="scheduled run: ${DEFAULT_BRANCH} is unchanged since the last successful scheduled run"
      else
         MODE=full
         REASON="scheduled run: ${DEFAULT_BRANCH} moved since the last successful scheduled run"
      fi
      set_jobs "${FULL_JOBS[@]}"
      ;;
   workflow_dispatch)
      if [ "$INPUT_FULL" = "false" ]; then
         MODE=fast
         REASON="manual run, full=false: the push subset"
         set_jobs "${FAST_JOBS[@]}"
      else
         MODE=full
         REASON="manual run, full=${INPUT_FULL:-true}: the full matrix"
         set_jobs "${FULL_JOBS[@]}"
      fi
      if [ -n "$INPUT_ONLY" ]; then
         expanded="$(expand_only "$INPUT_ONLY")"
         read -r -a picked <<<"$expanded"
         set_jobs "${picked[@]+"${picked[@]}"}"
         REASON="$REASON; restricted to ${expanded% }"
      fi
      ;;
   *)
      echo "ci_plan: unknown event '$EVENT'" >&2
      exit 2
      ;;
esac

emit mode "$MODE"
emit jobs "$JOBS"
emit reason "$REASON"
