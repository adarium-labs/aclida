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
# Fences are read as CommonMark does (3+ backticks or tildes, 0-3 spaces of indentation,
# language = first word of the info string, compared without case). Violations (each one
# exits 1 with a message on stderr that gives the README line):
#   - a fenced block of language Ada (any case, any fence form) that is not exactly
#     "```ada <name>.ads" or "```ada <name>.adb", with <name> a plain identifier
#     (no directory, no "..", no other extension): "```Ada x.adb", "````ada x.adb",
#     "~~~ada x.adb", an indented fence and an unlabelled "```ada" are all rejected;
#   - any other line outside a fence with a fence marker (3+ backticks or tildes) followed
#     by "ada", at any position and behind any prefix ("> ```ada x.adb" in a blockquote,
#     "- ```ada x.adb" in a list, a tab, ...): such a block cannot be compared;
#   - a label that occurs more than once in README.md;
#   - a labelled block without its closing fence;
#   - a labelled block with no file of that name in src/;
#   - a file of src/ that is not an Ada source (.ads/.adb) or has no labelled block;
#   - a file whose content differs from its block;
#   - no block is paired with a file of src/ (an empty src/ with a README without Ada
#     blocks would compare nothing, so it does not pass).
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

name_re='^[A-Za-z][A-Za-z0-9_]*\.(ads|adb)$'

BLOCKS_DIR="$(mktemp -d)"
trap 'rm -rf "$BLOCKS_DIR"' EXIT

# 1. Scan the README fences the way CommonMark does and sort the Ada ones out.
#    A fence is 3+ backticks or tildes, indented by 0-3 spaces; the language is the first
#    word of its info string, compared without case; the closing fence repeats the
#    character, at least as many times, and nothing else. Fenced text of any other
#    language (and text nested in a longer fence) is not looked at.
#    Every block whose language is Ada must be exactly "```ada <name>.ads|adb": its body
#    goes to $BLOCKS_DIR/<name>.block. awk prints one record per finding:
#    KIND <TAB> line <TAB> text, KIND in LABEL, BAD, DUP, UNCLOSED.
labels=()
while IFS=$'\t' read -r kind line_no text; do
   case "$kind" in
      LABEL) labels+=("$text") ;;
      BAD) fail "README.md:$line_no: code fence '$text' is not '\`\`\`ada <name>.ads' or '\`\`\`ada <name>.adb'" ;;
      DUP) fail "README.md:$line_no: label $text occurs more than once in README.md" ;;
      UNCLOSED) fail "README.md:$line_no: README block $text has no closing fence" ;;
   esac
done < <(awk -v dir="$BLOCKS_DIR" '
   # Sets F_CHAR, F_LEN, F_INFO when s is a fence line; returns 0 otherwise.
   function parse_fence(s,   ind, rest, c, n) {
      ind = 0
      while (substr(s, ind + 1, 1) == " ") ind++
      if (ind > 3) return 0
      rest = substr(s, ind + 1)
      c = substr(rest, 1, 1)
      if (c != "`" && c != "~") return 0
      n = 0
      while (substr(rest, n + 1, 1) == c) n++
      if (n < 3) return 0
      F_INFO = substr(rest, n + 1)
      if (c == "`" && index(F_INFO, "`") > 0) return 0
      F_CHAR = c
      F_LEN = n
      return 1
   }
   function is_ada(info,   first) {
      sub(/^[ \t]+/, "", info)
      split(info, w, /[ \t]+/)
      first = tolower(w[1])
      return first ~ /^\{?\.?ada([^a-z0-9_]|$)/
   }
   function show(s) { gsub(/\r/, "<CR>", s); return s }
   {
      raw = $0
      line = raw
      sub(/\r$/, "", line)
      if (!inside) {
         if (parse_fence(line) && is_ada(F_INFO)) {
            open_char = F_CHAR; open_len = F_LEN; open_line = NR; inside = 1; keep = 0; name = ""
            if (raw ~ /^```ada [A-Za-z][A-Za-z0-9_]*\.(ads|adb)$/) {
               name = substr(raw, 8)
               if (name in seen) { printf "DUP\t%d\t%s\n", NR, name }
               else {
                  seen[name] = 1; keep = 1; file = dir "/" name ".block"
                  printf "" > file
                  printf "LABEL\t%d\t%s\n", NR, name
               }
            } else {
               printf "BAD\t%d\t%s\n", NR, show(raw)
            }
         } else {
            # Global rule, whatever the container (blockquote, list, tab, deeper indent):
            # a line outside every column-0 fence that has a fence marker followed by "ada"
            # is an Ada block this scan cannot follow, so it is rejected.
            if (tolower(line) ~ /(```|~~~)[ \t{.]*ada([^a-z0-9_]|$)/) printf "BAD\t%d\t%s\n", NR, show(raw)
            if (parse_fence(line)) {
               open_char = F_CHAR; open_len = F_LEN; open_line = NR; inside = 1; keep = 0; name = ""
            }
         }
         next
      }
      # Inside a block: a closing fence is the same character, >= as many, then blanks.
      s = line
      ind = 0
      while (substr(s, ind + 1, 1) == " ") ind++
      rest = substr(s, ind + 1)
      n = 0
      while (substr(rest, n + 1, 1) == open_char) n++
      closing = (ind <= 3 && n >= open_len && substr(rest, n + 1) ~ /^[ \t]*$/)
      if (closing) {
         if (keep) close(file)
         inside = 0; keep = 0
         next
      }
      if (keep) print raw >> file
   }
   END {
      if (inside && keep) printf "UNCLOSED\t%d\t%s\n", open_line, name
   }' "$README")

in_labels() {
   local label
   for label in "${labels[@]:-}"; do
      [[ "$label" == "$1" ]] && return 0
   done
   return 1
}

# 2. Every file of src/ is an Ada source with exactly one block.
for src in "$SRC_DIR"/*; do
   [[ -e "$src" ]] || continue
   name="$(basename "$src")"
   if [[ ! -f "$src" || ! "$name" =~ $name_re ]]; then
      fail "$name is not an Ada source (.ads or .adb) in src/"
   elif ! in_labels "$name"; then
      fail "$name has no README block"
   fi
done

# 3. Every block has its file and equals it byte for byte.
#    A success needs at least one pair checked: with no pair, an empty src/ and a
#    README without Ada blocks would pass without comparing anything.
matched=0
for label in "${labels[@]:-}"; do
   [[ -n "$label" ]] || continue
   src="$SRC_DIR/$label"
   if [[ ! -f "$src" ]]; then
      fail "README block $label has no file in src/"
   elif ! cmp -s "$BLOCKS_DIR/$label.block" "$src"; then
      fail "$label differs from its README block"
      diff -u "$BLOCKS_DIR/$label.block" "$src" >&2 || true
   else
      matched=$((matched + 1))
   fi
done

if [[ $matched -eq 0 ]]; then
   fail "no README block is paired with a file of src/: nothing was compared"
fi

if [[ $rc -eq 0 ]]; then
   echo "check_readme_example: README quick start matches its example source"
fi
exit "$rc"
