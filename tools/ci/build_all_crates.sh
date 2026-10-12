#!/usr/bin/env bash
# build_all_crates.sh
# Build every first-party library crate in debug and release. This is the CI
# mirror of the local "builds (dev + release) of every crate" gate.
#
# The sibling path pins must be materialised first
# (tools/ci/checkout-siblings.sh).
#
# Usage:
#   tools/ci/build_all_crates.sh
#   STRING_TYPE=wide_string tools/ci/build_all_crates.sh
#
# Exit codes: 0 every crate built in both modes; 1 a build failed.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Dependency order: common first, cli (the aggregation point) last.
CRATES=(common style reflow layout aclida_terminal docgen cli)
STRING_TYPE="${STRING_TYPE:-standard}"
export STRING_TYPE

for crate in "${CRATES[@]}"; do
   for mode in debug release; do
      echo "=== build $crate ($mode, STRING_TYPE=$STRING_TYPE)"
      ( cd "$ROOT/libs/$crate" && ACLIDA_BUILD_MODE="$mode" alr -n build )
   done
done

echo "build_all_crates: all ${#CRATES[@]} crates built in debug and release"
