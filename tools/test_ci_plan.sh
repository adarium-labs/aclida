#!/usr/bin/env bash
# test_ci_plan.sh — self-test of tools/ci/ci_plan.sh and of its ignore list.
#
# Throw-away git repositories under mktemp; a stub curl answers the two read-only
# API calls of the plan (no network). Exit 0 when every case holds.
# Run: gmake test-ci-plan
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plan="$here/ci/ci_plan.sh"
list="$here/ci/paths_ignore.txt"
ci_yml="$here/../.github/workflows/ci.yml"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=ci-test GIT_AUTHOR_EMAIL=ci-test@example.invalid
export GIT_COMMITTER_NAME=ci-test GIT_COMMITTER_EMAIL=ci-test@example.invalid

cases=0
failures=0
# The job sets of the two selections the cases compare against (ci_plan.sh's
# FAST_JOBS and FULL_JOBS, as they appear in the output).
FAST_LIST=",text-io-gates,requirements,build-crates,unit-tests,prove-flow,"
FULL_LIST=",text-io-gates,requirements,build-crates,unit-tests,e2e,format-check,pot-check,"
FULL_LIST+="trace-check,report,prove-flow,"
# The push subset plus e2e: a push that changes a file the e2e step reads.
FAST_E2E_LIST=",text-io-gates,requirements,build-crates,unit-tests,e2e,prove-flow,"
RUN_RC=0 GOT_MODE="" GOT_JOBS="" ERR=""

new_repo () {   # new_repo DIR: an empty repository on branch main
   mkdir -p "$1"
   git -C "$1" init -q -b main
}

put () {        # put DIR REL: write REL (its own name) into DIR and stage it
   mkdir -p "$(dirname "$1/$2")"
   printf '%s\n' "$2" >"$1/$2"
   git -C "$1" add -- "$2"
}

commit () {     # commit DIR MESSAGE: commit what is staged; prints the new SHA
   git -C "$1" commit -q --allow-empty -m "$2"
   git -C "$1" rev-parse HEAD
}

# run_plan DIR SHA [VAR=VALUE...]: runs the plan in DIR with a clean environment.
# Later VAR=VALUE arguments override the defaults. Sets RUN_RC, GOT_MODE,
# GOT_JOBS and ERR (stderr).
run_plan () {
   local dir="$1" sha="$2" out="$work/output" err="$work/stderr"
   shift 2
   : >"$out"
   if (cd "$dir" && env -i PATH="$PATH" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
         EVENT=push REF_NAME=feature DEFAULT_BRANCH=main REPO= GITHUB_TOKEN= SKIP_API=1 \
         SHA="$sha" GITHUB_OUTPUT="$out" "$@" bash "$plan" >/dev/null 2>"$err"); then
      RUN_RC=0
   else
      RUN_RC=$?
   fi
   GOT_MODE="$(sed -n 's/^mode=//p' "$out")"
   GOT_JOBS="$(sed -n 's/^jobs=//p' "$out")"
   ERR="$(cat "$err")"
}

# expect NAME WANT DIR SHA [VAR=VALUE...]: WANT is one of
#   docs-only   mode docs-only, no job
#   fast        mode fast, the push subset
#   full        mode full, the full matrix
#   fast-e2e    mode fast, the push subset plus e2e (a file the e2e step reads)
#   pr-open     mode none, the push subset (a push under an open pull request)
#   skip-green  mode none, the full matrix (a scheduled run already green)
# and the jobs must be exactly the set WANT names.
expect () {
   local name="$1" want="$2" dir="$3" sha="$4" want_mode want_jobs
   shift 4
   cases=$((cases + 1))
   run_plan "$dir" "$sha" "$@"
   case "$want" in
      docs-only) want_mode=docs-only; want_jobs="," ;;
      fast) want_mode=fast; want_jobs="$FAST_LIST" ;;
      fast-e2e) want_mode=fast; want_jobs="$FAST_E2E_LIST" ;;
      full) want_mode=full; want_jobs="$FULL_LIST" ;;
      pr-open) want_mode=none; want_jobs="$FAST_LIST" ;;
      skip-green) want_mode=none; want_jobs="$FULL_LIST" ;;
   esac
   if [ "$RUN_RC" = 0 ] && [ "$GOT_MODE" = "$want_mode" ] && [ "$GOT_JOBS" = "$want_jobs" ]; then
      echo "ok   $name: $GOT_MODE"
   else
      failures=$((failures + 1))
      echo "KO   $name: want $want, got rc=$RUN_RC mode=$GOT_MODE jobs=$GOT_JOBS"
      if [ -n "$ERR" ]; then echo "     stderr: $ERR"; fi
   fi
}

# expect_stderr NAME SUBSTRING: the last run_plan must have said SUBSTRING.
expect_stderr () {
   cases=$((cases + 1))
   if [[ "$ERR" == *"$2"* ]]; then
      echo "ok   $1: stderr names the cause"
   else
      failures=$((failures + 1))
      echo "KO   $1: stderr lacks '$2': $ERR"
   fi
}

# --- fixtures ---------------------------------------------------------------

# ra: docs, docs, code, docs, revert of the code, revert of the docs.
ra="$work/ra"; new_repo "$ra"
put "$ra" docs/guide/reference/a.md; commit "$ra" "docs root" >/dev/null
put "$ra" docs/guide/reference/b.md; commit "$ra" "docs" >/dev/null
put "$ra" libs/code.ads; ra_code="$(commit "$ra" "code")"
put "$ra" docs/guide/reference/c.md; ra_docs="$(commit "$ra" "docs after code")"
git -C "$ra" rm -q libs/code.ads; ra_revert_code="$(commit "$ra" "revert code")"
git -C "$ra" rm -q docs/guide/reference/c.md; ra_revert_docs="$(commit "$ra" "revert docs")"

# rb: a rename from code to docs (both paths must count).
rb="$work/rb"; new_repo "$rb"
put "$rb" libs/old.ads; commit "$rb" "root" >/dev/null
mkdir -p "$rb/docs/guide/reference"; git -C "$rb" mv libs/old.ads docs/guide/reference/new.md
rb_mv="$(commit "$rb" "rename code to docs")"

# rc: a rename from docs to code.
rc="$work/rc"; new_repo "$rc"
put "$rc" docs/guide/reference/old.md; commit "$rc" "root" >/dev/null
mkdir -p "$rc/libs"; git -C "$rc" mv docs/guide/reference/old.md libs/new.ads
rc_mv="$(commit "$rc" "rename docs to code")"

# rd: a merge whose first-parent diff brings a code file.
rd="$work/rd"; new_repo "$rd"
put "$rd" docs/guide/reference/a.md; commit "$rd" "root" >/dev/null
git -C "$rd" switch -q -c feat; put "$rd" libs/f.ads; commit "$rd" "feat code" >/dev/null
git -C "$rd" switch -q main; put "$rd" docs/guide/reference/b.md; commit "$rd" "main docs" >/dev/null
git -C "$rd" merge -q --no-ff -m merge feat
rd_merge="$(git -C "$rd" rev-parse HEAD)"

# re: a merge of a docs-only branch onto a code main (first parent is main).
re="$work/re"; new_repo "$re"
put "$re" libs/x.ads; commit "$re" "root" >/dev/null
git -C "$re" switch -q -c feat; put "$re" docs/guide/reference/f.md; commit "$re" "feat docs" >/dev/null
git -C "$re" switch -q main; git -C "$re" merge -q --no-ff -m merge feat
re_merge="$(git -C "$re" rev-parse HEAD)"

# rf: an empty commit; rg: a root commit with code; rh: a root commit with docs.
rf="$work/rf"; new_repo "$rf"
put "$rf" libs/x.ads; commit "$rf" "root" >/dev/null
rf_empty="$(commit "$rf" "empty")"
rg="$work/rg"; new_repo "$rg"; put "$rg" libs/x.ads; rg_root="$(commit "$rg" "root code")"
rh="$work/rh"; new_repo "$rh"; put "$rh" docs/guide/reference/a.md; rh_root="$(commit "$rh" "root docs")"

# ri: the ignore list's matching rules (root-anchored names, dir/** at any depth).
ri="$work/ri"; new_repo "$ri"
put "$ri" docs/guide/reference/a.md; commit "$ri" "root" >/dev/null
put "$ri" README.md; ri_readme="$(commit "$ri" "root README")"
put "$ri" sub/README.md; ri_sub_readme="$(commit "$ri" "nested README")"
put "$ri" docs/adrx/y.md; ri_adrx="$(commit "$ri" "docs/adrx is not docs/adr")"
put "$ri" docs/adr/0001.md; ri_adr="$(commit "$ri" "docs/adr at depth")"
# The how-to page checked by the e2e step is not ignored; a listed how-to page is.
put "$ri" docs/guide/how-to/convert-text-at-the-boundary.md; ri_guide_page="$(commit "$ri" "checked guide page")"
put "$ri" docs/guide/how-to/validate-input.md; ri_guide_listed="$(commit "$ri" "listed guide page")"
put "$ri" libs/common/examples/utf8_interop/src/x.adb; ri_example="$(commit "$ri" "example crate source")"
put "$ri" libs/common/src/x.ads; ri_common_src="$(commit "$ri" "library source, not an e2e input")"

# rj: a shallow clone, so the first parent of its tip is absent.
rj="$work/rj"; new_repo "$rj"
put "$rj" libs/x.ads; commit "$rj" "root" >/dev/null
put "$rj" docs/guide/reference/a.md; commit "$rj" "docs" >/dev/null
git clone -q --depth 1 "file://$rj" "$work/rj-shallow"
rj_shallow_tip="$(git -C "$work/rj-shallow" rev-parse HEAD)"

# Stub curl: answers the two read-only API calls of the plan, nothing else.
stub="$work/stub"; mkdir -p "$stub"
cat >"$stub/curl" <<'EOF'
#!/usr/bin/env bash
# Stub of curl for tools/test_ci_plan.sh: the URL is the last argument.
for url; do :; done
case "$url" in
   */pulls\?*) printf '%s' "${STUB_PULLS:-[]}" ;;
   */actions/workflows/*) printf '{"workflow_runs":[{"head_sha":"%s"}]}' "${STUB_RUN_SHA:-}" ;;
   *) exit 22 ;;
esac
EOF
chmod +x "$stub/curl"

# --- the decision on a push, from its last commit ---------------------------

expect "push: last commit is code after docs" fast "$ra" "$ra_code"
expect "push: last commit is docs after code" docs-only "$ra" "$ra_docs"
expect "push: last commit reverts a code file" fast "$ra" "$ra_revert_code"
expect "push: last commit reverts a docs file" docs-only "$ra" "$ra_revert_docs"
expect "push: rename code to docs counts the code side" fast "$rb" "$rb_mv"
expect "push: rename docs to code counts the code side" fast "$rc" "$rc_mv"
expect "push: merge, first-parent diff brings code" fast "$rd" "$rd_merge"
expect "push: merge, first-parent diff is docs only" docs-only "$re" "$re_merge"
expect "push: empty commit selects none" docs-only "$rf" "$rf_empty"
expect "push: root commit with code" fast "$rg" "$rg_root"
expect "push: root commit with docs only" docs-only "$rh" "$rh_root"
expect "push: root README.md is ignored" docs-only "$ri" "$ri_readme"
expect "push: nested README.md is not ignored" fast "$ri" "$ri_sub_readme"
expect "push: docs/adrx is not under docs/adr/**" fast "$ri" "$ri_adrx"
expect "push: docs/adr/** is ignored at depth" docs-only "$ri" "$ri_adr"
expect "push: the e2e-checked guide page selects e2e" fast-e2e "$ri" "$ri_guide_page"
expect "push: a listed how-to page is ignored" docs-only "$ri" "$ri_guide_listed"
expect "push: an example crate file selects e2e" fast-e2e "$ri" "$ri_example"
expect "push: a library source selects no e2e" fast "$ri" "$ri_common_src"

# Unreadable history never selects none.
expect "push: shallow clone, first parent absent" fast "$work/rj-shallow" "$rj_shallow_tip"
expect_stderr "push: shallow clone, first parent absent" "is not in the clone"
expect "push: not a repository" fast "$work/rh" 1111111111111111111111111111111111111111
expect "push: unknown SHA" fast "$ra" 0123456789abcdef0123456789abcdef01234567
expect "push: empty SHA" fast "$ra" ""

# --- the API-dependent branches, with the stub -------------------------------

stub_path="PATH=$stub:$PATH"
expect "push: open pull request wins over code" pr-open "$ra" "$ra_code" \
   "$stub_path" SKIP_API=0 REPO=o/r GITHUB_TOKEN=t 'STUB_PULLS=[{"number":7}]'
expect "push: no open pull request, code commit" fast "$ra" "$ra_code" \
   "$stub_path" SKIP_API=0 REPO=o/r GITHUB_TOKEN=t STUB_PULLS='[]'
expect "push: open pull request, docs-only commit" docs-only "$ra" "$ra_docs" \
   "$stub_path" SKIP_API=0 REPO=o/r GITHUB_TOKEN=t 'STUB_PULLS=[{"number":7}]'
expect "schedule: default branch unchanged" skip-green "$ra" "$ra_code" \
   EVENT=schedule "$stub_path" SKIP_API=0 REPO=o/r GITHUB_TOKEN=t "STUB_RUN_SHA=$ra_code"
expect "schedule: default branch moved" full "$ra" "$ra_code" \
   EVENT=schedule "$stub_path" SKIP_API=0 REPO=o/r GITHUB_TOKEN=t "STUB_RUN_SHA=$ra_docs"

# --- the event table: main's decision beside this tree's ---------------------

# main (21c368d2) is the baseline of every row. Its push trigger is part of the
# baseline too: main's ci.yml gives `push` a paths-ignore list, so a push whose
# files are all covered starts no run at all, open pull request or not. An `eq`
# row must emit main's mode and jobs exactly. A `push` row is checked against its
# expected selection; its main column is main's push trigger: "docs-only ,"
# (no run, empty job set) when main_push_runs says no, else main's ci_plan.sh.
main_ref=21c368d2
main_plan="$work/main-ci_plan.sh"
if ! git -C "$here/.." show "$main_ref:tools/ci/ci_plan.sh" >"$main_plan" 2>/dev/null; then
   echo "KO   baseline: $main_ref:tools/ci/ci_plan.sh is not in this clone"
   exit 1
fi
main_wf="$work/main-ci.yml"
if ! git -C "$here/.." show "$main_ref:.github/workflows/ci.yml" >"$main_wf" 2>/dev/null; then
   echo "KO   baseline: $main_ref:.github/workflows/ci.yml is not in this clone"
   exit 1
fi
# The push trigger's paths-ignore entries of main's workflow (the `- '...'` lines
# between `push:` and `pull_request:`).
main_push_ignore=()
while IFS= read -r pattern; do
   main_push_ignore+=("$pattern")
done < <(awk '/^  push:/{f=1;next} /^  pull_request:/{f=0} f' "$main_wf" \
   | sed -n "s/^      - '\(.*\)'\$/\1/p")
if [ "${#main_push_ignore[@]}" -eq 0 ]; then
   echo "KO   baseline: no paths-ignore under push in $main_ref:.github/workflows/ci.yml"
   exit 1
fi

# main_push_covers FILE: 0 when main's push paths-ignore list covers FILE.
main_push_covers () {
   local file="$1" pattern dir
   for pattern in "${main_push_ignore[@]}"; do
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

# main_push_runs DIR SHA: 0 when main's push trigger starts a run for SHA, i.e.
# when some file SHA changes against its first parent (the empty tree for a root
# commit) is not covered by the list. The same last-commit scope as ci_plan.sh.
main_push_runs () {
   local dir="$1" sha="$2" base file
   if git -C "$dir" rev-parse -q --verify "$sha^" >/dev/null 2>&1; then
      base="$sha^"
   else
      base="$(git hash-object -t tree /dev/null)"
   fi
   while IFS= read -r -d '' file; do
      main_push_covers "$file" || return 0
   done < <(git -C "$dir" diff --no-renames --name-only -z "$base" "$sha")
   return 1
}

# plan_at SCRIPT DIR SHA [VAR=VALUE...]: prints "MODE JOBS" that SCRIPT emits for
# the event; prints "rc=N" and returns 1 when it fails.
plan_at () {
   local script="$1" dir="$2" sha="$3" out="$work/row-output" rc=0
   shift 3
   : >"$out"
   (cd "$dir" && env -i PATH="$PATH" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
         EVENT=push REF_NAME=feature DEFAULT_BRANCH=main REPO= GITHUB_TOKEN= SKIP_API=1 \
         SHA="$sha" GITHUB_OUTPUT="$out" "$@" bash "$script" >/dev/null 2>"$work/row-stderr") || rc=$?
   if [ "$rc" != 0 ]; then echo "rc=$rc"; return 1; fi
   echo "$(sed -n 's/^mode=//p' "$out") $(sed -n 's/^jobs=//p' "$out")"
}

# row LABEL KIND EXPECTED DIR SHA [VAR=VALUE...]: KIND is eq or push; EXPECTED is
# "MODE JOBS" (push rows only). Prints one table line.
row () {
   local label="$1" kind="$2" want="$3" dir="$4" sha="$5" main_out head_out check
   shift 5
   cases=$((cases + 1))
   if [ "$kind" = push ] && ! main_push_runs "$dir" "$sha"; then
      main_out="docs-only ,"
   elif ! main_out="$(plan_at "$main_plan" "$dir" "$sha" "$@")"; then
      failures=$((failures + 1)); echo "KO   $label: main's plan failed: $main_out"; return 0
   fi
   if ! head_out="$(plan_at "$plan" "$dir" "$sha" "$@")"; then
      failures=$((failures + 1)); echo "KO   $label: this plan failed: $head_out"; return 0
   fi
   if [ "$kind" = eq ]; then want="$main_out"; check="= main"; else check="expected"; fi
   if [ "$head_out" = "$want" ]; then
      check="ok ($check)"
   else
      failures=$((failures + 1)); check="KO ($check: want $want)"
   fi
   printf '%-46s | %-60s | %-60s | %s\n' "$label" "$main_out" "$head_out" "$check"
}

stub_pr="PATH=$stub:$PATH"
api_env="SKIP_API=0 REPO=o/r GITHUB_TOKEN=t"
pr_open='STUB_PULLS=[{"number":7}]'
echo
echo "event table: main = 21c368d2 tools/ci/ci_plan.sh, HEAD = this tree"
printf '%-46s | %-60s | %-60s | %s\n' event 'main (mode jobs)' 'HEAD (mode jobs)' check
row 'push: code commit, no open pull request' push "fast $FAST_LIST" "$ra" "$ra_code"
row 'push: docs-only commit after code, no PR' push "docs-only ," "$ra" "$ra_docs"
row 'push: docs-only root commit, no PR' push "docs-only ," "$rh" "$rh_root"
row 'push: code root commit, no PR' push "fast $FAST_LIST" "$rg" "$rg_root"
row 'push: code commit, open PR' eq '' "$ra" "$ra_code" "$stub_pr" $api_env "$pr_open"
row 'push: docs-only commit, open PR' push "docs-only ," "$ra" "$ra_docs" "$stub_pr" $api_env "$pr_open"
row 'pull_request' eq '' "$ra" "$ra_code" EVENT=pull_request
row 'schedule: default branch unchanged' eq '' "$ra" "$ra_code" EVENT=schedule "$stub_pr" \
   $api_env "STUB_RUN_SHA=$ra_code"
row 'schedule: default branch moved' eq '' "$ra" "$ra_code" EVENT=schedule "$stub_pr" \
   $api_env "STUB_RUN_SHA=$ra_docs"
row 'workflow_dispatch: default inputs' eq '' "$ra" "$ra_code" EVENT=workflow_dispatch
row 'workflow_dispatch: full=false' eq '' "$ra" "$ra_code" EVENT=workflow_dispatch INPUT_FULL=false
row 'workflow_dispatch: only=e2e' eq '' "$ra" "$ra_code" EVENT=workflow_dispatch INPUT_ONLY=e2e
row 'workflow_dispatch: full=false only=prove-flow' eq '' "$ra" "$ra_code" \
   EVENT=workflow_dispatch INPUT_FULL=false INPUT_ONLY=prove-flow
echo

# --- the ignore list itself -------------------------------------------------

# A pattern the matcher does not implement is refused, never silently read.
mkdir -p "$work/bad"
cp "$plan" "$work/bad/ci_plan.sh"
printf 'docs/*\n' >"$work/bad/paths_ignore.txt"
cases=$((cases + 1))
bad_rc=0
(cd "$ra" && env -i PATH="$PATH" SHA="$ra_code" EVENT=push REF_NAME=feature DEFAULT_BRANCH=main \
   SKIP_API=1 GITHUB_OUTPUT="$work/bad-out" bash "$work/bad/ci_plan.sh" \
   >/dev/null 2>"$work/bad-err") || bad_rc=$?
if [ "$bad_rc" = 2 ] && grep -q 'unsupported pattern' "$work/bad-err"; then
   echo "ok   ignore list: unsupported pattern refused (exit 2)"
else
   failures=$((failures + 1))
   echo "KO   ignore list: unsupported pattern: rc=$bad_rc stderr=$(cat "$work/bad-err")"
fi

# The pull_request trigger keeps its own copy of the list (ci.yml has no YAML
# anchors); both must name the same paths, and push must carry none.
expected="$(grep -v '^#' "$list" | grep -v '^$' || true)"
pr_list="$(awk '/^  pull_request:/{f=1;next} /^  workflow_dispatch:/{f=0} f' "$ci_yml" \
   | sed -n "s/^      - '\(.*\)'\$/\1/p")"
push_block="$(awk '/^  push:/{f=1;next} /^  pull_request:/{f=0} f' "$ci_yml" \
   | grep -v '^[[:space:]]*#' || true)"
cases=$((cases + 1))
if [ -n "$expected" ] && [ "$expected" = "$pr_list" ] && ! grep -q 'paths-ignore' <<<"$push_block"; then
   echo "ok   ignore list: pull_request copy equals tools/ci/paths_ignore.txt; push has none"
else
   failures=$((failures + 1))
   echo "KO   ignore list: ci.yml pull_request copy or push block differs from paths_ignore.txt"
fi

echo "ci_plan self-test: $cases case(s), $failures failure(s)"
[ "$failures" -eq 0 ]
