#!/usr/bin/env bash
# build_all_crates.sh
# Build every first-party library crate, development then release. This is the
# CI mirror of the local "builds (dev + release) of every crate" gate, and it
# leaves libs/cli behind so the tree the cache saves is the one consumers use.
#
# The sibling path pins must be materialised first
# (tools/ci/checkout-siblings.sh).
#
# Every build passes the CI gprbuild switches (`-s -m -m2`, see
# tools/ci/ci_build_switches.sh), so a build tree restored from cache is
# reused exactly when its sources are unchanged.
#
# Why each mode is a *separate invocation* and why the release phase ends on
# libs/cli:
#
#   * Alire gives the crate `alr build` was invoked in the DEVELOPMENT profile
#     (-Og -g) unless `--release` is given, and every dependency the RELEASE
#     profile (-O3 -gnatn). Each crate is built alone, once per profile: the
#     development pass with no flag, the release pass with `alr build --release`
#     (the root too, not only its dependencies). Without the flag a "release"
#     pass would leave the crate's own root in development.
#   * `-s` then correctly recompiles any tree whose recorded switches differ
#     from the current config. A consumer (unit-tests, e2e,
#     prove) restores the saved tree and builds in *its* root crate, so a
#     mixed tree would be partly recompiled on every consumer.
#   * A final `alr build --profiles='*=release'` from libs/cli compiles both the
#     root and the whole dependency closure with the release switches — the
#     same configuration the test crates and docgen build it with. That is the
#     state worth caching, and it makes the consumer's first build a no-op.
#
# ACLIDA_BUILD_MODE is still set: the .gpr files declare it as the external
# that selects their build mode, and a future crate may consume it. It changes
# no switch today: the `--release` flag of the release pass is what selects the
# profile.
#
# Exit codes: 0 every crate built in both modes and the closure normalised; 1 a
# build of one crate in one mode failed (`<crate> (<mode>) build failed`). A
# failure of the final release normalisation (libs/cli, libs/docgen) exits with
# alr's return code and prints no dedicated message.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Dependency order: common first, cli (the aggregation point) last.
CRATES=(common style reflow layout aclida_terminal docgen cli)

# shellcheck source=tools/ci/ci_build_switches.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/ci_build_switches.sh"

for crate in "${CRATES[@]}"; do
   for mode in debug release; do
      if [ "$mode" = release ]; then
         alr_build=(alr -n build --release)
      else
         alr_build=(alr -n build)
      fi
      echo "=== build $crate ($mode)"
      ( cd "$ROOT/libs/$crate" &&
        ACLIDA_BUILD_MODE="$mode" "${alr_build[@]}" -- "${ACLIDA_CI_GPRBUILD_SWITCHES[@]}" ) ||
         { echo "build_all_crates: $crate ($mode) build failed" >&2; exit 1; }
   done
done

# Normalise the tree to one profile, built the way the consumers build it.
#
#   * libs/cli's release pass covers cli and everything cli imports (common,
#     style, aclida_terminal) — what the suites and e2e consume.
#   * libs/docgen is a separate root (cli never imports docgen), so it needs
#     its own release pass, or the docgen suite would recompile the whole tool.
echo "=== normalise the closure to the release profile (roots: libs/cli, libs/docgen)"
for root in cli docgen; do
   echo "--- $root"
   ( cd "$ROOT/libs/$root" &&
     alr -n build --profiles='*=release' -- "${ACLIDA_CI_GPRBUILD_SWITCHES[@]}" )
done

echo "build_all_crates: all ${#CRATES[@]} crates built in development and release, closure normalised to release"
