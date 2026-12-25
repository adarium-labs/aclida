#!/usr/bin/env bash
#
# Regenerate libs/common/src/aclida-utf_8-ucd_case_tables.ads/.adb and
# libs/cli/src/aclida-cli-short_names-ucd_table.ads from the
# Unicode Character Database files vendored in tools/ucd/data/VERSION.
#
# Usage (from anywhere):
#   tools/ucd/regenerate.sh [VERSION]     # VERSION defaults to 18.0.0
#
# Builds the generator with `alr build` (the Alire toolchain) and runs it on
# tools/ucd/data/VERSION. The output is deterministic: running this on
# unchanged data leaves the generated files byte-identical.

set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
version="${1:-18.0.0}"
data="$root/tools/ucd/data/$version"

if [[ ! -f "$data/UnicodeData.txt" ]]; then
  echo "regenerate.sh: no UCD data for version $version in $data" >&2
  exit 1
fi

(cd "$root/tools/ucd" && alr -q build)
"$root/tools/ucd/bin/ucd_generator" "$data" "$root/libs/common/src" "$root/libs/cli/src"

# The generated files are formatted like the other sources (tools/format_code.sh: the same
# gnatformat options, run through the Alire toolchain of libs/cli).
formatter="${GNATFORMAT:-$(command -v gnatformat 2>/dev/null || echo "$HOME/.alire/bin/gnatformat")}"
generated=("$root/libs/common/src/aclida-utf_8-ucd_case_tables.ads" "$root/libs/common/src/aclida-utf_8-ucd_case_tables.adb"
           "$root/libs/cli/src/aclida-cli-short_names-ucd_table.ads")
(cd "$root/libs/cli" && alr exec -- "$formatter" --no-project -w 120 --charset utf-8 "${generated[@]}")
