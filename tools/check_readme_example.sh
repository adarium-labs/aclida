#!/usr/bin/env bash
# check_readme_example.sh
#
# Fail when a source file of the README quick start example differs from the
# Ada code block of README.md that carries the same file name:
#
#   ```ada hello_cli.adb
#   ...
#   ```
#
# Every file of libs/cli/examples/readme_quickstart/src must have such a block,
# and every labelled block must have such a file. The example is built and run
# by the test suite, so the README code is compiled as it is shown.
#
# Usage: tools/check_readme_example.sh
# Exit:  0 in sync, 1 on any difference or missing block or file.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
README="$REPO_ROOT/README.md"
SRC_DIR="$REPO_ROOT/libs/cli/examples/readme_quickstart/src"

rc=0

# Print the body of the first ```ada <name> block of README.md (fence excluded).
extract_block() {
   awk -v want="$1" 'BEGIN { head = "```ada " want }
      $0 == head { inside = 1; next }
      inside && /^```$/ { exit }
      inside' "$README"
}

for src in "$SRC_DIR"/*.ads "$SRC_DIR"/*.adb; do
   [[ -e "$src" ]] || continue
   name="$(basename "$src")"
   tmp="$(mktemp)"
   extract_block "$name" > "$tmp"
   if [[ ! -s "$tmp" ]]; then
      echo "check_readme_example: no README block for $name" >&2
      rc=1
   elif ! cmp -s "$tmp" "$src"; then
      echo "check_readme_example: $name differs from its README block" >&2
      diff -u "$tmp" "$src" >&2 || true
      rc=1
   fi
   rm -f "$tmp"
done

# The reverse direction: every labelled block must have its source file.
while IFS= read -r label; do
   name="${label#\`\`\`ada }"
   if [[ ! -f "$SRC_DIR/$name" ]]; then
      echo "check_readme_example: README block $name has no file in src/" >&2
      rc=1
   fi
done < <(grep -E '^```ada [^ ]+$' "$README" || true)

if [[ $rc -eq 0 ]]; then
   echo "check_readme_example: README quick start matches its example source"
fi
exit "$rc"
