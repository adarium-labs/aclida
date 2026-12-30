#!/usr/bin/env bash
# grep-gate.sh — U6 gate: no anystrings / String_Type reference left in the U6 scope.
# Scope: libs/cli/examples, libs/docgen, README.md, docs/guide (git-tracked files only; obj/ alire/ bin/ lib/ skipped).
# Exceptions (listed below): the two guide pages that name the anystrings pin and the sibling-library table. True while
# anystrings stays a dependency; they are handled in U7, not here.
# Exit 0 when no line matches, 1 otherwise; every matching line is printed as file:line:text.
set -euo pipefail

PATTERN='String_Types?\b|To_String_Type|[Aa]nystrings?\b|Code_Point_Length|use type String_Type|uxstring|vss_text'
SCOPE=(libs/cli/examples libs/docgen README.md docs/guide)
EXCEPTIONS=(
  docs/guide/explanation/design-philosophy.md
  docs/guide/how-to/use-aclida-in-a-crate.md
)

cd "$(git rev-parse --show-toplevel)"

found=0
while IFS= read -r file; do
  case "$file" in
    "${EXCEPTIONS[0]}" | "${EXCEPTIONS[1]}") continue ;;
    */obj/* | */alire/* | */bin/* | */lib/*) continue ;;
  esac
  if grep -HnIE -- "$PATTERN" "$file"; then
    found=1
  fi
done < <(git ls-files -- "${SCOPE[@]}")

if ((found)); then
  echo "grep-gate: FAIL (references above)" >&2
  exit 1
fi
echo "grep-gate: OK (no reference in scope)"
exit 0
