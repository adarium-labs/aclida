#!/usr/bin/env bash
# check_readme_example.sh
#
# Keep the README quick start example in sync with its README code blocks.
# A block of README.md stands for one file of the example and carries its name:
#
#   ```ada hello_cli.adb
#   ...
#   ```
#
# Violations (each one exits 1 with a message on stderr):
#   - a ```ada fence that is not "```ada <name>.ads" or "```ada <name>.adb",
#     where <name> is a plain identifier (no directory, no "..", no other extension);
#   - a label that occurs more than once in README.md;
#   - a labelled block without its closing fence;
#   - a labelled block with no file of that name in src/;
#   - a file of src/ that is not an Ada source (.ads/.adb) or has no labelled block;
#   - a file whose content differs from its block.
#
# Environment (tools/test_check_readme_example.sh uses them on fixtures):
#   CHECK_README_FILE   README to read (default: README.md of this repository)
#   CHECK_README_SRC    source directory (default: libs/cli/examples/readme_quickstart/src)
#
# Usage: tools/check_readme_example.sh
# Exit:  0 in sync; 1 on a violation; 2 when the README or the source directory is missing.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
README="${CHECK_README_FILE:-$REPO_ROOT/README.md}"
SRC_DIR="${CHECK_README_SRC:-$REPO_ROOT/libs/cli/examples/readme_quickstart/src}"

if [[ ! -f "$README" ]]; then
   echo "check_readme_example: no README at $README" >&2
   exit 2
fi
if [[ ! -d "$SRC_DIR" ]]; then
   echo "check_readme_example: no source directory $SRC_DIR" >&2
   exit 2
fi

rc=0
fail() {
   echo "check_readme_example: $*" >&2
   rc=1
}

label_re='^```ada ([A-Za-z][A-Za-z0-9_]*\.(ads|adb))$'
name_re='^[A-Za-z][A-Za-z0-9_]*\.(ads|adb)$'

# 1. Every ```ada fence must be a valid label; collect the labels in order.
labels=()
while IFS= read -r entry; do
   line_no="${entry%%:*}"
   text="${entry#*:}"
   if [[ "$text" =~ $label_re ]]; then
      labels+=("${BASH_REMATCH[1]}")
   else
      fail "README.md:$line_no: code fence '$text' is not '\`\`\`ada <name>.ads' or '\`\`\`ada <name>.adb'"
   fi
done < <(grep -n '^```ada' "$README" || true)

in_labels() {
   local label
   for label in "${labels[@]:-}"; do
      [[ "$label" == "$1" ]] && return 0
   done
   return 1
}

# 2. A label names one block only.
dups="$(printf '%s\n' "${labels[@]:-}" | sort | uniq -d)"
while IFS= read -r dup; do
   [[ -n "$dup" ]] && fail "label $dup occurs more than once in README.md"
done <<< "$dups"

# 3. Every file of src/ is an Ada source with exactly one block.
for src in "$SRC_DIR"/*; do
   [[ -e "$src" ]] || continue
   name="$(basename "$src")"
   if [[ ! -f "$src" || ! "$name" =~ $name_re ]]; then
      fail "$name is not an Ada source (.ads or .adb) in src/"
   elif ! in_labels "$name"; then
      fail "$name has no README block"
   fi
done

# 4. Every block is closed, has its file, and equals it byte for byte.
# Prints the body of the ```ada <name> block; exits 3 when the fence is not closed.
extract_block() {
   awk -v want="$1" '
      BEGIN { head = "```ada " want }
      !inside && $0 == head { inside = 1; next }
      inside && $0 == "```" { closed = 1; exit }
      inside { print }
      END { if (inside && !closed) exit 3 }' "$README"
}

for label in "${labels[@]:-}"; do
   [[ -n "$label" ]] || continue
   src="$SRC_DIR/$label"
   if [[ ! -f "$src" ]]; then
      fail "README block $label has no file in src/"
      continue
   fi
   tmp="$(mktemp)"
   if ! extract_block "$label" > "$tmp"; then
      fail "README block $label has no closing fence"
   elif ! cmp -s "$tmp" "$src"; then
      fail "$label differs from its README block"
      diff -u "$tmp" "$src" >&2 || true
   fi
   rm -f "$tmp"
done

if [[ $rc -eq 0 ]]; then
   echo "check_readme_example: README quick start matches its example source"
fi
exit "$rc"
