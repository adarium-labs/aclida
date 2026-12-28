#!/usr/bin/env bash
# test_run_local_stage.sh — self-test of the staging of tools/ci/run-local.sh:
# stage_snapshot and stage_import_origin_main (origin/main, full history, copied
# into the staging).
#
# The two functions are extracted from the script under test (default
# tools/ci/run-local.sh; `--script PATH` tests another copy, e.g. the one from
# HEAD, which must fail the first case). Throw-away repositories under mktemp;
# a fake `git` on PATH makes the fetch fail for the failure case. No network,
# no act. Exit 0 when every check holds.
# Run: gmake test-run-local-stage
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/ci/run-local.sh"
if [ "${1:-}" = "--script" ]; then script="$2"; fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=ci-test GIT_AUTHOR_EMAIL=ci-test@example.invalid
export GIT_COMMITTER_NAME=ci-test GIT_COMMITTER_EMAIL=ci-test@example.invalid

checks=0
failures=0
ok () {   # ok LABEL COMMAND...: one check; the command's status says whether it holds
   local label="$1"
   shift
   checks=$((checks + 1))
   if "$@" >/dev/null 2>&1; then
      echo "ok:   $label"
   else
      echo "FAIL: $label"
      failures=$((failures + 1))
   fi
}

extract () {   # extract FUNC FILE: FUNC's definition, from its header to the closing brace
   awk -v h="$1 () {" 'index($0, h) == 1 { p = 1 } p { print } p && /^}/ { exit }' "$2"
}

fns="$work/stage-fns.sh"
{ extract stage_snapshot "$script"; extract stage_import_origin_main "$script"; } >"$fns"

run_stage () {   # run_stage ROOT STAGE OUT ERR: stage_snapshot as run-local.sh runs it
   (
      ROOT="$1"
      STAGE="$2"
      export ROOT STAGE
      # shellcheck source=/dev/null
      . "$fns"
      stage_snapshot
   ) >"$3" 2>"$4"
}

# Fixture: an upstream with three commits, a clone of it (so the clone owns
# refs/remotes/origin/main), then uncommitted edits in the clone.
up="$work/upstream"
src="$work/src"
git init -q -b main "$up"
for v in v1 v2 v3; do
   printf '%s\n' "$v" >"$up/lib.txt"
   git -C "$up" add lib.txt
   git -C "$up" commit -q -m "$v"
done
c1="$(git -C "$up" rev-parse HEAD~2)"
c3="$(git -C "$up" rev-parse HEAD)"
git clone -q "$up" "$src"
printf 'dirty\n' >"$src/lib.txt"
printf 'new\n' >"$src/new.txt"

# Case A: origin/main present in the source.
stageA="$work/stage-a"
run_stage "$src" "$stageA" "$work/outA" "$work/errA"
rcA=$?
wantA="    origin/main imported: $(git -C "$stageA" rev-parse --short "$c3") ($c3)"
ok "A: staging returns 0" [ "$rcA" -eq 0 ]
ok "A: origin/main in the staging is the source's origin/main" \
   [ "$(git -C "$stageA" rev-parse refs/remotes/origin/main 2>/dev/null)" = "$c3" ]
ok "A: ancestor c1 (two commits below origin/main) is resolvable" \
   git -C "$stageA" cat-file -e "$c1^{commit}"
ok "A: blob of that ancestor is readable" \
   [ "$(git -C "$stageA" show "$c1:lib.txt" 2>/dev/null)" = v1 ]
ok "A: c1 is an ancestor of origin/main in the staging" \
   git -C "$stageA" merge-base --is-ancestor "$c1" refs/remotes/origin/main
ok "A: snapshot HEAD still has no parent" \
   [ "$(git -C "$stageA" rev-list --parents -n1 HEAD | wc -w)" -eq 1 ]
ok "A: HEAD carries the captured working-tree content" \
   [ "$(git -C "$stageA" show HEAD:lib.txt)" = dirty ]
ok "A: HEAD carries the untracked file" git -C "$stageA" cat-file -e HEAD:new.txt
ok "A: no alternates in the staging" [ ! -e "$stageA/.git/objects/info/alternates" ]
ok "A: no FETCH_HEAD written in the staging" [ ! -e "$stageA/.git/FETCH_HEAD" ]
ok "A: import line logged with the imported SHA" grep -Fxq "$wantA" "$work/outA"
ok "A: no ERROR line" [ ! -s "$work/errA" ]

# Case B: the source has no origin/main.
lone="$work/lone"
git init -q -b main "$lone"
printf 'x\n' >"$lone/f.txt"
git -C "$lone" add f.txt
git -C "$lone" commit -q -m x
stageB="$work/stage-b"
run_stage "$lone" "$stageB" "$work/outB" "$work/errB"
rcB=$?
wantB="run-local: ERROR: origin/main is missing in $lone (no refs/remotes/origin/main); "
wantB+="the SPARK_Mode ratchet and test-ci-plan will fail on it"
ok "B: staging still returns 0 (other jobs keep their staging)" [ "$rcB" -eq 0 ]
ok "B: exact ERROR line naming the missing ref" grep -Fxq "$wantB" "$work/errB"
ok "B: no origin/main ref invented in the staging" \
   [ -z "$(git -C "$stageB" for-each-ref refs/remotes)" ]
ok "B: snapshot kept, root commit" [ "$(git -C "$stageB" rev-list --parents -n1 HEAD | wc -w)" -eq 1 ]
ok "B: snapshot kept, files present" [ -f "$stageB/f.txt" ]

# Case C: origin/main present but the fetch fails (fake git: fetch exits 1).
fakebin="$work/fakebin"
mkdir -p "$fakebin"
real_git="$(command -v git)"
cat >"$fakebin/git" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
   [ "\$a" = fetch ] && { echo "fake git: fetch refused" >&2; exit 1; }
done
exec "$real_git" "\$@"
EOF
chmod +x "$fakebin/git"
stageC="$work/stage-c"
PATH="$fakebin:$PATH" run_stage "$src" "$stageC" "$work/outC" "$work/errC"
rcC=$?
wantC="run-local: ERROR: cannot import origin/main from $src into the staging (git fetch failed); "
wantC+="the SPARK_Mode ratchet and test-ci-plan will fail on it"
ok "C: staging still returns 0" [ "$rcC" -eq 0 ]
ok "C: exact ERROR line naming the failed fetch" grep -Fxq "$wantC" "$work/errC"
ok "C: no import line when the fetch failed" \
   [ -z "$(grep 'origin/main imported' "$work/outC")" ]
ok "C: snapshot kept, root commit" [ "$(git -C "$stageC" rev-list --parents -n1 HEAD | wc -w)" -eq 1 ]
ok "C: snapshot kept, files present" [ -f "$stageC/new.txt" ]

echo "checks=$checks failures=$failures"
[ "$failures" -eq 0 ]
