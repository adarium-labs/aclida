#!/usr/bin/env bash
# test_check_unicode_version.sh
#
# Regression tests of tools/check_unicode_version.sh. Each case builds a
# throw-away tree with the three files the checker reads and checks the exit
# status and the message. The repository files are never read or written.
#
# Usage: tools/test_check_unicode_version.sh
# Exit:  0 when every case passes; 1 otherwise.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHECK="$REPO_ROOT/tools/check_unicode_version.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# make_tree DIR UMWI ACLIDA TABLES: a fixture tree; an empty value omits that line.
make_tree() {
  local dir="$1" umwi="$2" aclida="$3" tables="$4"
  mkdir -p "$dir/tools/ci" "$dir/libs/common/src"
  {
    echo "# umwi: dual licence (8033181); UCD ${umwi} tables (20ffbd5); pin moved 2026-11-28."
    echo "umwi|https://github.com/mosteo/umwi.git|20ffbd514bd3f062f83a56f85b6a5af662894d05"
  } > "$dir/tools/ci/siblings.txt"
  if [[ -n "$umwi" ]]; then :; else sed -i '/^# umwi:/d' "$dir/tools/ci/siblings.txt"; fi
  {
    echo "package Aclida.UTF_8 is"
    [[ -n "$aclida" ]] && echo "   UNICODE_VERSION : constant String := \"${aclida}\";"
    echo "end Aclida.UTF_8;"
  } > "$dir/libs/common/src/aclida-utf_8.ads"
  {
    echo "package Aclida.UTF_8.UCD_Case_Tables is"
    [[ -n "$tables" ]] && echo "   UCD_Version : constant String := \"${tables}\";"
    echo "end Aclida.UTF_8.UCD_Case_Tables;"
  } > "$dir/libs/common/src/aclida-utf_8-ucd_case_tables.ads"
}

case_no=0
failures=0

# expect NAME EXPECTED_RC MUST_CONTAIN DIR: runs the checker on DIR.
expect() {
  local name="$1" want_rc="$2" needle="$3" dir="$4"
  local out rc=0
  case_no=$((case_no + 1))
  out="$(bash "$CHECK" "$dir" 2>&1)" || rc=$?
  if [[ "$rc" -ne "$want_rc" ]] || ! grep -qF -- "$needle" <<<"$out"; then
    echo "not ok $case_no - $name (rc=$rc, want $want_rc; output: $out)"
    failures=$((failures + 1))
  else
    echo "ok $case_no - $name"
  fi
}

make_tree "$WORK/agree" "18.0.0" "18.0.0" "18.0.0"
expect "all three agree" 0 "OK: Unicode 18.0.0" "$WORK/agree"

make_tree "$WORK/umwi_behind" "17.0.0" "18.0.0" "18.0.0"
expect "umwi record differs" 1 "mismatch" "$WORK/umwi_behind"

make_tree "$WORK/constant_behind" "18.0.0" "15.1.0" "18.0.0"
expect "UNICODE_VERSION differs" 1 "mismatch" "$WORK/constant_behind"

make_tree "$WORK/tables_behind" "18.0.0" "18.0.0" "15.1.0"
expect "UCD_Version of the tables differs" 1 "mismatch" "$WORK/tables_behind"

make_tree "$WORK/no_umwi" "" "18.0.0" "18.0.0"
expect "umwi record missing" 2 "no umwi line" "$WORK/no_umwi"

make_tree "$WORK/no_constant" "18.0.0" "" "18.0.0"
expect "UNICODE_VERSION missing" 2 "no UNICODE_VERSION" "$WORK/no_constant"

make_tree "$WORK/no_tables" "18.0.0" "18.0.0" ""
expect "UCD_Version missing" 2 "no UCD_Version" "$WORK/no_tables"

expect "repository tree" 0 "OK: Unicode" "$REPO_ROOT"

echo "$case_no case(s), $failures failure(s)"
[[ "$failures" -eq 0 ]]
