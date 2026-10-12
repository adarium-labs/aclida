#!/usr/bin/env bash
# checkout-siblings.sh
# Materialise the six path-pinned sibling checkouts CI needs, next to the
# aclida checkout, at the commits recorded in tools/ci/siblings.txt.
#
# Alire resolves the `[[pins]] ... path = "../../../<name>"` entries of
# libs/*/alire.toml against the checkout's parent directory, so every sibling
# lands in $(dirname <repo>)/<name>. The script is idempotent: an existing
# sibling is fetched rather than re-cloned.
#
# Wiring: the workflow caches $(dirname <repo>)/{anystring,umwi,...}, so a
# warm run only verifies the commit is present.
#
# Usage:
#   tools/ci/checkout-siblings.sh                 # siblings next to the repo
#   SIBLINGS_DIR=/tmp/sib tools/ci/checkout-siblings.sh
#
# Exit codes: 0 every sibling is at its pinned commit; 1 a commit cannot be
# fetched (with a message naming the unreachable remote) or a patch fails.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
LIST="$SCRIPT_DIR/siblings.txt"
SIBLINGS_DIR="${SIBLINGS_DIR:-$(dirname "$ROOT")}"

[ -f "$LIST" ] || { echo "checkout-siblings: $LIST missing" >&2; exit 1; }
mkdir -p "$SIBLINGS_DIR"
SIBLINGS_DIR="$(cd "$SIBLINGS_DIR" && pwd)"

fail () { echo "checkout-siblings: $*" >&2; exit 1; }

while IFS='|' read -r name remote commit ref base patch; do
   # Tolerate leading/trailing blanks and comment/blank rows.
   name="${name#"${name%%[![:space:]]*}"}"; name="${name%"${name##*[![:space:]]}"}"
   [ -z "$name" ] && continue
   case "$name" in \#*) continue ;; esac
   dest="$SIBLINGS_DIR/$name"

   if [ ! -d "$dest/.git" ]; then
      git init -q "$dest"
      git -C "$dest" remote add origin "$remote"
   fi
   git -C "$dest" remote set-url origin "$remote"

   # Fetch until the pinned commit is present, then check it out.
   if ! git -C "$dest" cat-file -e "$commit^{commit}" 2>/dev/null; then
      if [ -n "$ref" ]; then
         git -C "$dest" fetch -q origin "$ref" \
            || fail "$name: cannot fetch $ref from $remote"
      else
         git -C "$dest" fetch -q origin \
            "+refs/heads/*:refs/remotes/origin/*" "+refs/tags/*:refs/tags/*" \
            || fail "$name: cannot fetch from $remote"
      fi
   fi

   if git -C "$dest" cat-file -e "$commit^{commit}" 2>/dev/null; then
      git -C "$dest" checkout -q -f --detach "$commit"
      echo "ok     $name @ $commit"
      continue
   fi

   # The commit is not published (unpushed local commit): reconstruct its tree
   # from a fetchable base plus the recorded patch.
   if [ -n "$base" ] && [ -n "$patch" ]; then
      git -C "$dest" fetch -q origin "+refs/heads/*:refs/remotes/origin/*" "+refs/tags/*:refs/tags/*" \
         || fail "$name: cannot fetch from $remote"
      git -C "$dest" cat-file -e "$base^{commit}" 2>/dev/null \
         || fail "$name: base commit $base not reachable from $remote"
      git -C "$dest" checkout -q -f --detach "$base"
      git -C "$dest" apply "$ROOT/$patch" \
         || fail "$name: cannot apply $patch on $base"
      echo "ok     $name @ $commit (base $base + ${patch##*/})"
      continue
   fi

   fail "$name: commit $commit is not reachable from $remote (no public ref, no patch fallback)"
done < "$LIST"

# When the checkouts live somewhere other than the repository's parent (the
# workflow caches them under the workspace), expose them where the Alire
# `../../../<name>` path pins look for them.
LINK_ROOT="$(cd "$(dirname "$ROOT")" && pwd)"
if [ "$(cd "$SIBLINGS_DIR" && pwd)" != "$LINK_ROOT" ]; then
   while IFS='|' read -r name _rest; do
      name="${name#"${name%%[![:space:]]*}"}"; name="${name%"${name##*[![:space:]]}"}"
      [ -z "$name" ] && continue
      case "$name" in \#*) continue ;; esac
      ln -sfn "$SIBLINGS_DIR/$name" "$LINK_ROOT/$name"
   done < "$LIST"
fi
