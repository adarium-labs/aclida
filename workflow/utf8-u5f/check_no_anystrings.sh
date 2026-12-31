#!/usr/bin/env bash
# check_no_anystrings.sh - U5f gate: no anystrings usage in the test code (libs/*/tests).
#
# Usage:
#   check_no_anystrings.sh              walk the file system under libs/*/tests and scan every .ads, .adb,
#                                       .gpr, .toml, .sh and .py file found (git is not consulted: an untracked
#                                       file, a file matched by a .gitignore and a file whose name git would
#                                       quote are all scanned)
#   check_no_anystrings.sh FILE...      scan only the given paths, each taken as is (spaces, non-ASCII)
#   check_no_anystrings.sh --self-test  check the scanner on built-in witness files and trees
#
# The walk prunes the directories that the builds generate (listed on stderr when found, see excluded_dirs
# below). Nothing else is filtered.
#
# A finding is a code line that contains String_Types, String_Type (whole word),
# Ada.Strings.Unbounded or anystring, case-insensitively. A mention inside a string
# literal counts (conservative).
#
# Scope rule (U5f-8b): under libs/docgen/tests (lot U6, not this lot) the Ada.Strings.Unbounded
# pattern is not a finding; String_Types, String_Type and anystring stay findings everywhere.
# The rule applies to walked files and to explicit arguments alike. The exempt tree is matched on the normalised
# absolute path of the file, with a directory boundary: "..", a sibling name or a same-named tree outside the
# repository do not match. The path is the one of the file the argument finally names: symbolic links are followed,
# so a link under the exempt tree to a file outside it is checked (an unresolvable path is checked too).
#
# For .ads/.adb/.gpr files, the text of a comment is ignored: a "--" opens a comment only
# when it sits outside a string literal ("..." with "" as an escaped quote) and outside a
# character literal ('"', '-', ''', ...). For any other file (.toml, .sh, .py, ...) no comment is
# removed: every line is scanned. An unclosed string literal runs to the end of its line (the
# rest of the line is then code: conservative).
#
# Exit status: 0 no finding, 1 at least one finding, 2 usage or environment error (an argument that is
# not a regular file, no libs/*/tests directory, a failed walk).

set -euo pipefail

# CHECK_NO_ANYSTRINGS_ROOT lets the self-test point the walk at a scratch tree.
root=${CHECK_NO_ANYSTRINGS_ROOT:-$(git rev-parse --show-toplevel)}

# Directories pruned by the walk: build and dependency outputs, never sources. Taken from the repository
# .gitignore (obj/, lib/, bin/, alire/, config/) and from the test projects (Object_Dir "obj", Exec_Dir "bin",
# Library_Dir "lib" of the seam libraries; "obj-negative" and "bin-negative" of the probe_help_surface negative
# project; config/ and alire/ written by alr; .alire is the Alire cache name). No tracked file lives in one.
excluded_dirs=(obj obj-negative bin bin-negative lib alire .alire config)

# Tree where the Ada.Strings.Unbounded pattern is not checked (lot U6 owns its strings).
unbounded_exempt_dir='libs/docgen/tests'
# Its absolute, symlink-resolved form under the root; empty when the tree does not exist (then nothing is exempt).
unbounded_exempt_abs=$(cd "$root/$unbounded_exempt_dir" 2>/dev/null && pwd -P) || unbounded_exempt_abs=""

# ERE applied to lower-cased code text (awk has no \b). re_scoped: the anystrings patterns, checked everywhere;
# re_full: plus Ada.Strings.Unbounded, checked outside unbounded_exempt_dir.
re_scoped='(^|[^a-z0-9_])string_types?([^a-z0-9_]|$)|anystring'
re_full="$re_scoped|ada[.]strings[.]unbounded"

# abs_of PATH: print PATH with its directory made absolute ("." and ".." resolved, symlinked directories
# resolved); the file name is kept as is. Fails when the directory does not exist.
abs_of() {
  local dir
  dir=$(cd -P -- "$(dirname -- "$1")" 2>/dev/null && pwd -P) || return 1
  printf '%s/%s\n' "$dir" "$(basename -- "$1")"
}

# resolve_abs PATH: print the absolute path of the file that PATH finally names. Each symbolic link of the chain is
# followed (a relative target is taken from the directory of its link) and every step is made physical by abs_of.
# Fails when a link is broken, a directory does not exist or the chain has more than 40 links.
resolve_abs() {
  local p n=0 t
  p=$(abs_of "$1") || return 1
  while [ -L "$p" ]; do
    n=$((n + 1))
    [ "$n" -le 40 ] || return 1
    t=$(readlink -- "$p") || return 1
    case "$t" in
      /*) p=$t ;;
      *) p=$(dirname -- "$p")/$t ;;
    esac
    p=$(abs_of "$p") || return 1
  done
  printf '%s\n' "$p"
}

# scan FILE...: print each finding as "name:line: text"; set the global total to their number.
scan() {
  local f rel abs out ada re_file
  total=0
  for f in "$@"; do
    # A NUL byte does not skip the file: it is reported on stderr and the file is scanned as text
    # (LC_ALL=C awk reads the NUL as an ordinary byte).
    if ! cmp -s <(tr -d '\000' < "$f") "$f"; then
      echo "check_no_anystrings: NUL byte(s) in $f: scanned as text" >&2
    fi
    rel=${f#"$root"/}
    case "$f" in
      *.ads | *.adb | *.gpr) ada=1 ;;
      *) ada=0 ;;
    esac
    # Exempt only a file whose resolved absolute path (links followed) lies under the exempt tree, the separator
    # included: "libs/docgen/tests/../../cli/...", a same-named tree outside the root or a link from the exempt tree
    # to a file outside it is checked. When the path cannot be resolved, abs is empty and the file is checked.
    abs=$(resolve_abs "$f") || abs=""
    re_file=$re_full
    if [ -n "$unbounded_exempt_abs" ] && [ -n "$abs" ]; then
      case "$abs" in
        "$unbounded_exempt_abs"/*) re_file=$re_scoped ;;
      esac
    fi
    out=$(LC_ALL=C awk -v name="$rel" -v re="$re_file" -v ada="$ada" '
      # code_of: the part of an Ada line before a comment, literals kept.
      function code_of(s,   n, i, c, out, instr) {
        n = length(s); out = ""; instr = 0; i = 1
        while (i <= n) {
          c = substr(s, i, 1)
          if (instr) {
            out = out c
            if (c == "\042") {
              if (substr(s, i + 1, 1) == "\042") { out = out c; i += 2; continue }
              instr = 0
            }
            i++
            continue
          }
          if (c == "\042") { instr = 1; out = out c; i++; continue }
          if (c == "\047" && substr(s, i + 2, 1) == "\047") { out = out substr(s, i, 3); i += 3; continue }
          if (c == "-" && substr(s, i + 1, 1) == "-") break
          out = out c
          i++
        }
        return out
      }
      {
        t = (ada == "1") ? code_of($0) : $0
        if (tolower(t) ~ re) printf "%s:%d: %s\n", name, FNR, $0
      }
    ' "$f")
    if [ -n "$out" ]; then
      printf '%s\n' "$out"
      total=$((total + $(printf '%s\n' "$out" | wc -l)))
    fi
  done
}

# self_test: line witnesses ("expected_rc|file|content"; 1 = finding, 0 = clean), then tree witnesses.
self_test() {
  local tmp n=0 bad=0 expect name content rc self t errf
  self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
  tmp=$(mktemp -d)
  check() { # check LABEL EXPECTED_RC ACTUAL_RC
    n=$((n + 1))
    if [ "$2" != "$3" ]; then
      echo "self-test FAIL: $1 expected rc $2, got $3"
      bad=$((bad + 1))
    fi
  }
  while IFS='|' read -r expect name content; do
    printf '%s\n' "$content" > "$tmp/$name"
    rc=0
    bash "$self" "$tmp/$name" > "$tmp/out" 2>&1 || rc=$?
    check "$name: $content" "$expect" "$rc"
  done <<'EOF'
1|put_line.adb|   Put_Line ("--"); String_Types.Foo;
0|trailing.ads|X : Integer; -- String_Types
0|comment.ads|   -- String_Type
1|char_quote.adb|C : Character := '"'; Y : String_Type;
1|escaped.adb|S : String := "a""--b"; with String_Types;
1|literal.adb|Put ("String_Types")
1|witness.toml|# anystring
0|attr_length.adb|N : Natural := X'Length; -- String_Types
0|attr_pos.adb|N : Natural := Character'Pos (' '); -- String_Type
0|attr_pos_dash.adb|N : Natural := Character'Pos ('-'); -- String_Types
1|apostrophe.adb|C : Character := '''; Y : String_Type;
0|apostrophe_comment.adb|C : Character := '''; -- String_Types
1|unclosed.adb|S : String := "abc String_Types
1|unclosed_dashes.adb|S : String := "abc; -- String_Types
EOF
  # A file with a NUL byte is scanned, not skipped, and reported on stderr.
  printf 'with String_Types;\n\000\n' > "$tmp/nul.adb"
  rc=0
  bash "$self" "$tmp/nul.adb" > "$tmp/out" 2> "$tmp/err" || rc=$?
  check "NUL byte file is scanned" 1 "$rc"
  grep -q 'NUL byte' "$tmp/err" || check "NUL byte file is reported on stderr" 0 1
  # Scope rule: Unbounded under the docgen test tree is not a finding; String_Types there still is.
  mkdir -p "$tmp/$unbounded_exempt_dir/src"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/$unbounded_exempt_dir/src/exempt_unbounded.adb"
  # The scratch tree is the root here: its docgen tests tree is the one exempted.
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp" bash "$self" "$tmp/$unbounded_exempt_dir/src/exempt_unbounded.adb" > "$tmp/out" 2>&1 || rc=$?
  check "Unbounded under $unbounded_exempt_dir is not reported" 0 "$rc"
  printf 'with String_Types;\n' > "$tmp/$unbounded_exempt_dir/src/exempt_string_types.adb"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp" bash "$self" "$tmp/$unbounded_exempt_dir/src/exempt_string_types.adb" > "$tmp/out" 2>&1 || rc=$?
  check "String_Types under $unbounded_exempt_dir is reported" 1 "$rc"
  # Directory-bounded exemption (U5f-8c): a path that reaches the docgen tree only through "..", a sibling
  # whose name starts with "tests", or a same-named tree outside the root is checked; an absolute path under
  # the root's docgen tests tree is exempt.
  mkdir -p "$tmp/scope/libs/cli/tests/src" "$tmp/scope/libs/docgen/tests/src" "$tmp/scope/libs/docgen/tests2" \
    "$tmp/outside/x/libs/docgen/tests"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/scope/libs/cli/tests/src/cli_probe.adb"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/scope/libs/docgen/tests/src/docgen_probe.adb"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/scope/libs/docgen/tests2/sibling_probe.adb"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/outside/x/libs/docgen/tests/homonym_probe.adb"
  rc=0
  (cd "$tmp/scope" && CHECK_NO_ANYSTRINGS_ROOT="$tmp/scope" bash "$self" \
    libs/docgen/tests/../../cli/tests/src/cli_probe.adb > "$tmp/out" 2>&1) || rc=$?
  check "relative path leaving docgen through .. is reported" 1 "$rc"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp/scope" bash "$self" "$tmp/scope/libs/docgen/tests/src/docgen_probe.adb" \
    > "$tmp/out" 2>&1 || rc=$?
  check "absolute path under the root's docgen tests is not reported" 0 "$rc"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp/scope" bash "$self" "$tmp/scope/libs/docgen/tests2/sibling_probe.adb" \
    > "$tmp/out" 2>&1 || rc=$?
  check "sibling tests2 directory is reported" 1 "$rc"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp/scope" bash "$self" "$tmp/outside/x/libs/docgen/tests/homonym_probe.adb" \
    > "$tmp/out" 2>&1 || rc=$?
  check "same-named docgen tree outside the root is reported" 1 "$rc"
  # Symbolic links: the exemption is decided on the file the argument finally names, links followed. A link under the
  # docgen tests tree whose chain (two links) ends at an outside Unbounded file is checked; a link to a file under
  # the same tree is not.
  mkdir -p "$tmp/links/outside" "$tmp/links/libs/docgen/tests/src"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/links/outside/real.adb"
  printf 'with Ada.Strings.Unbounded;\n' > "$tmp/links/libs/docgen/tests/src/own.adb"
  ln -s "$tmp/links/outside/real.adb" "$tmp/links/libs/docgen/tests/src/hop.adb"
  ln -s "$tmp/links/libs/docgen/tests/src/hop.adb" "$tmp/links/libs/docgen/tests/src/to_outside.adb"
  ln -s own.adb "$tmp/links/libs/docgen/tests/src/to_own.adb"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp/links" bash "$self" "$tmp/links/libs/docgen/tests/src/to_outside.adb" \
    > "$tmp/out" 2>&1 || rc=$?
  check "link under docgen tests chained to an outside Unbounded file is reported" 1 "$rc"
  rc=0
  CHECK_NO_ANYSTRINGS_ROOT="$tmp/links" bash "$self" "$tmp/links/libs/docgen/tests/src/to_own.adb" \
    > "$tmp/out" 2>&1 || rc=$?
  check "link under docgen tests to a file under docgen tests is not reported" 0 "$rc"
  # Tree witnesses: one scratch git repository per case, with a libs/a/tests tree.
  tree() { # tree NAME: prepare $t, a libs/a/tests tree inside a fresh git repository
    t=$tmp/$1
    mkdir -p "$t/libs/a/tests/src"
    git init -q "$t"
  }
  run_tree() { # run_tree NAME: set rc, write stdout to $tmp/out and stderr to $errf
    errf=$tmp/err
    rc=0
    (cd "$tmp/$1" && CHECK_NO_ANYSTRINGS_ROOT="$tmp/$1" bash "$self" > "$tmp/out" 2> "$errf") || rc=$?
  }
  # Untracked file matched by a local .gitignore: examined.
  tree ignored
  printf 'ignored.adb\n' > "$t/libs/a/tests/src/.gitignore"
  printf 'with String_Types;\n' > "$t/libs/a/tests/src/ignored.adb"
  run_tree ignored
  check "untracked ignored file is examined" 1 "$rc"
  grep -q 'src/ignored.adb:1:' "$tmp/out" || check "ignored file is reported" 0 1
  # Name with a space and a non-ASCII character (git would quote it): examined.
  tree spaced
  printf 'with String_Types;\n' > "$t/libs/a/tests/src/sp ace é.adb"
  run_tree spaced
  check "name with a space and a non-ASCII character is examined" 1 "$rc"
  grep -q 'sp ace é.adb:1:' "$tmp/out" || check "spaced file is reported" 0 1
  # The same name as an argument.
  rc=0
  bash "$self" "$t/libs/a/tests/src/sp ace é.adb" > "$tmp/out" 2>&1 || rc=$?
  check "argument with a space and a non-ASCII character" 1 "$rc"
  # Files under obj/ and lib/ only: excluded, and listed on stderr.
  tree pruned
  mkdir -p "$t/libs/a/tests/obj" "$t/libs/a/tests/seam/lib"
  printf 'with String_Types;\n' > "$t/libs/a/tests/obj/gen.adb"
  printf 'with String_Types;\n' > "$t/libs/a/tests/seam/lib/gen.ads"
  printf 'package P is end P;\n' > "$t/libs/a/tests/src/p.ads"
  run_tree pruned
  check "files under obj/ and lib/ are excluded" 0 "$rc"
  grep -q 'excluded directory: .*libs/a/tests/obj$' "$errf" || check "obj/ is listed on stderr" 0 1
  grep -q 'excluded directory: .*libs/a/tests/seam/lib$' "$errf" || check "lib/ is listed on stderr" 0 1
  # Only the selected extensions are scanned.
  tree ext
  printf 'anystring\n' > "$t/libs/a/tests/src/notes.md"
  printf 'anystring\n' > "$t/libs/a/tests/src/tool.py"
  run_tree ext
  check ".md is not scanned, .py is" 1 "$rc"
  [ "$(grep -c ':1:' "$tmp/out")" = 1 ] || check "only the .py file is reported" 0 1
  # Nonexistent argument: usage error.
  rc=0
  bash "$self" "$tmp/does not exist.adb" > "$tmp/out" 2>&1 || rc=$?
  check "nonexistent argument" 2 "$rc"
  rm -rf "$tmp"
  if [ "$bad" -gt 0 ]; then
    echo "check_no_anystrings: self-test $bad failure(s) out of $n"
    return 1
  fi
  echo "check_no_anystrings: self-test $n case(s) ok"
}

if [ "${1:-}" = "--self-test" ]; then
  self_test
  exit $?
fi

if [ "$#" -eq 0 ]; then
  echo "check_no_anystrings: Unbounded check skipped under $unbounded_exempt_dir (lot U6)" >&2
  dirs=()
  for d in "$root"/libs/*/tests; do
    if [ -d "$d" ]; then
      dirs+=("$d")
    fi
  done
  if [ "${#dirs[@]}" -eq 0 ]; then
    echo "check_no_anystrings: no libs/*/tests directory under $root" >&2
    exit 2
  fi
  prune=()
  for d in "${excluded_dirs[@]}"; do
    prune+=(-o -name "$d")
  done
  prune=("${prune[@]:1}")
  list=$(mktemp)
  trap 'rm -f "$list"' EXIT
  # Excluded directories found, reported on stderr.
  find "${dirs[@]}" -type d \( "${prune[@]}" \) -prune -print |
    LC_ALL=C sort | sed 's|^|check_no_anystrings: excluded directory: |' >&2
  find "${dirs[@]}" -type d \( "${prune[@]}" \) -prune -o -type f \
    \( -name '*.ads' -o -name '*.adb' -o -name '*.gpr' -o -name '*.toml' -o -name '*.sh' -o -name '*.py' \) \
    -print0 > "$list" || {
    echo "check_no_anystrings: the walk of libs/*/tests failed" >&2
    exit 2
  }
  files=()
  while IFS= read -r -d '' f; do
    files+=("$f")
  done < "$list"
else
  files=("$@")
  for f in "${files[@]}"; do
    if [ ! -f "$f" ]; then
      echo "check_no_anystrings: not a regular file: $f" >&2
      exit 2
    fi
  done
fi

scan ${files[@]+"${files[@]}"}
if [ "$total" -gt 0 ]; then
  echo "check_no_anystrings: $total finding(s)"
  exit 1
fi
echo "check_no_anystrings: 0 finding(s)"
exit 0
