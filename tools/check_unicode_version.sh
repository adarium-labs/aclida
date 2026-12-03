#!/usr/bin/env bash
# check_unicode_version.sh
#
# Fails (exit 1) when the Unicode version used by libs/common differs from the
# umwi tables recorded in tools/ci/siblings.txt. Three values must agree:
#   - the umwi record:            "UCD <v> tables" on the umwi line of siblings.txt
#   - Aclida.UTF_8.UNICODE_VERSION (libs/common/src/aclida-utf_8.ads)
#   - Aclida.UTF_8.UCD_Case_Tables.UCD_Version (generated tables)
# Requirement: llr_39_nfr_backlog.13 (workflow/utf8-string-type, sub-lot U2).
#
# Usage: tools/check_unicode_version.sh [ROOT]   (ROOT defaults to the repository root)
# Exit:  0 when the three agree; 1 on a mismatch; 2 when a value cannot be read.

set -euo pipefail

ROOT="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
SIBLINGS="$ROOT/tools/ci/siblings.txt"
UTF_8_ADS="$ROOT/libs/common/src/aclida-utf_8.ads"
TABLES_ADS="$ROOT/libs/common/src/aclida-utf_8-ucd_case_tables.ads"

die() {
  echo "check_unicode_version: ERROR: $*" >&2
  exit 2
}

for f in "$SIBLINGS" "$UTF_8_ADS" "$TABLES_ADS"; do
  [[ -f "$f" ]] || die "missing file: $f"
done

umwi_line="$(grep -E '^# umwi:' "$SIBLINGS" || true)"
[[ -n "$umwi_line" ]] || die "no umwi line in $SIBLINGS"
umwi_version="$(sed -n 's/.*UCD \([0-9][0-9.]*\) tables.*/\1/p' <<<"$umwi_line" | head -n 1)"
[[ -n "$umwi_version" ]] || die "no 'UCD <version> tables' on the umwi line of $SIBLINGS"

aclida_version="$(sed -n 's/^ *UNICODE_VERSION : constant String := "\([^"]*\)";.*/\1/p' "$UTF_8_ADS" | head -n 1)"
[[ -n "$aclida_version" ]] || die "no UNICODE_VERSION constant in $UTF_8_ADS"

tables_version="$(sed -n 's/^ *UCD_Version : constant String := "\([^"]*\)";.*/\1/p' "$TABLES_ADS" | head -n 1)"
[[ -n "$tables_version" ]] || die "no UCD_Version constant in $TABLES_ADS"

if [[ "$umwi_version" == "$aclida_version" && "$umwi_version" == "$tables_version" ]]; then
  echo "check_unicode_version: OK: Unicode $umwi_version (umwi, Aclida.UTF_8.UNICODE_VERSION, UCD_Case_Tables)"
  exit 0
fi

echo "check_unicode_version: FAIL: Unicode version mismatch:" >&2
echo "  umwi record (tools/ci/siblings.txt):                 $umwi_version" >&2
echo "  Aclida.UTF_8.UNICODE_VERSION (aclida-utf_8.ads):    $aclida_version" >&2
echo "  Aclida.UTF_8.UCD_Case_Tables.UCD_Version (tables):  $tables_version" >&2
echo "  Change the three together: tools/ucd/README.md, 'Changing the Unicode version'." >&2
exit 1
