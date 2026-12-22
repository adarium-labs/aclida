#!/usr/bin/env bash
# whitespace_proof.sh [REF_ORIG REF_TARGET]
#
# Proves that a reformatting changed whitespace only.
#
#   no argument          original = HEAD, target = working tree (before the commit)
#   REF_ORIG REF_TARGET  original = REF_ORIG, target = REF_TARGET (replay after the commit,
#                        e.g. `HEAD~1 HEAD`)
#
# Scope: the Ada sources (*.ads, *.adb) that differ between original and target. Non-Ada files
# (for instance .serena/project.yml, edited outside this lot) and the two proof files are out of
# scope by construction.
#
# For each file: strip every space, tab, CR, LF, FF and VT from both versions and compare the
# results byte for byte. Equal -> `OK <file>`, else `DIFF <file>` with the first differing byte.
# Also checks: no generated file (`GENERATED`, a `config/*_config.*` path), no line longer than
# 120 characters in the target (`LONG <file>:<line>`).
#
# Exit: 0 when no DIFF, GENERATED or LONG; 1 otherwise; 2 usage.
# Full output: `bash workflow/format-drift/whitespace_proof.sh > workflow/format-drift/whitespace_proof.txt`.

set -euo pipefail

case $# in
    0) ORIG=HEAD; TARGET="" ;;
    2) ORIG=$1; TARGET=$2 ;;
    *) echo "usage: whitespace_proof.sh [REF_ORIG REF_TARGET]" >&2; exit 2 ;;
esac

cd "$(git rev-parse --show-toplevel)"

TMP_A=$(mktemp)
TMP_B=$(mktemp)
trap 'rm -f "$TMP_A" "$TMP_B"' EXIT

# Changed Ada sources; the pathspec leaves out everything else, the proof files included.
if [[ -z $TARGET ]]; then
    mapfile -t FILES < <(git diff --name-only "$ORIG" -- '*.ads' '*.adb')
else
    mapfile -t FILES < <(git diff --name-only "$ORIG" "$TARGET" -- '*.ads' '*.adb')
fi

# Content of a file in the target: the working tree, or the given ref.
target_content() {
    if [[ -z $TARGET ]]; then
        cat -- "$1"
    else
        git show "$TARGET:$1"
    fi
}

n=0; ok=0; diff=0; gen=0; long=0

for f in ${FILES[@]+"${FILES[@]}"}; do
    n=$((n + 1))

    # Generated configuration: must never be in a formatting commit.
    if [[ $f == config/* || $f == */config/* ]] && [[ $(basename -- "$f") == *_config.* ]]; then
        echo "GENERATED $f"
        gen=$((gen + 1))
        continue
    fi

    # Original missing (file added by the diff): nothing to compare with.
    if ! git show "$ORIG:$f" >"$TMP_A.raw" 2>/dev/null; then
        echo "DIFF $f (absent in $ORIG)"
        diff=$((diff + 1))
        continue
    fi

    tr -d ' \t\r\n\f\v' <"$TMP_A.raw" >"$TMP_A"
    rm -f "$TMP_A.raw"
    target_content "$f" | tr -d ' \t\r\n\f\v' >"$TMP_B"

    if cmp -s "$TMP_A" "$TMP_B"; then
        echo "OK $f"
        ok=$((ok + 1))
    else
        echo "DIFF $f"
        cmp "$TMP_A" "$TMP_B" | sed 's/^/    /' || true
        diff=$((diff + 1))
    fi

    # Line width (gnatyM120) on the target version.
    while read -r line; do
        echo "LONG $f:$line"
        long=$((long + 1))
    done < <(target_content "$f" | awk 'length > 120 { print FNR }')
done

echo "files=$n ok=$ok diff=$diff"
echo "generated=$gen long=$long"

if (( diff > 0 || gen > 0 || long > 0 )); then
    exit 1
fi
exit 0
