#!/usr/bin/env bash
# regen_pot.sh
# Regenerate libs/cli/po/aclida_cli.pot from the framework sources, or
# verify the committed skeleton is up to date (drift check, FUNC-I18N-006).
#
# The catalogue is emitted by the Libadalang-based extractor in this crate
# (tools/i18n_extract), driven by libs/cli/aclida_cli.gpr with --base-dir
# libs/cli so every `#:` reference reads src/... relative to the crate.
#
# Usage:
#   scripts/regen_pot.sh              regenerate libs/cli/po/aclida_cli.pot
#   scripts/regen_pot.sh --check      fail (exit 1) when the committed .pot
#                                     differs from a fresh emission
#   scripts/regen_pot.sh --no-build   skip the extractor build
#
# Exit codes:
#   0  the committed catalogue matches (--check) or was rewritten
#   1  drift detected (--check), extractor failure, or a build error
#   2  invalid invocation
#
# Notes:
# * The extractor runs inside the libs/cli Alire environment (`alr exec`),
#   which is where the imported project files of aclida_cli.gpr resolve.
# * A deterministic emission is a precondition: identical sources produce a
#   byte-identical skeleton, so a plain `cmp` is the whole drift check.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXTRACTOR_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$EXTRACTOR_DIR/../.." && pwd)"

CLI_DIR="$REPO_ROOT/libs/cli"
GPR="aclida_cli.gpr"
POT_REL="po/aclida_cli.pot"
POT="$CLI_DIR/$POT_REL"
BIN="$EXTRACTOR_DIR/bin/i18n_extract-main"

MODE="regen"
BUILD=1

for arg in "$@"; do
   case "$arg" in
      --check)    MODE="check" ;;
      --no-build) BUILD=0 ;;
      -h|--help)
         sed -n '2,20p' "${BASH_SOURCE[0]}"
         exit 0 ;;
      *)
         echo "regen_pot.sh: unknown argument: $arg" >&2
         exit 2 ;;
   esac
done

if [[ "$BUILD" -eq 1 ]]; then
   ( cd "$EXTRACTOR_DIR" && alr build )
fi

if [[ ! -x "$BIN" ]]; then
   echo "regen_pot.sh: extractor not built: $BIN (run without --no-build)" >&2
   exit 1
fi

# aclida_cli.gpr imports config/aclida_cli_config.gpr, which Alire GENERATES;
# it is absent from a fresh checkout (`config/` is gitignored), so the
# extractor fails with "imported project file ... not found" until a build has
# run in libs/cli. Generate it when missing: this is what `make
# generate-config` does, and it costs a second (no compilation).
if [[ ! -f "$CLI_DIR/config/aclida_cli_config.gpr" ]]; then
   echo "regen_pot.sh: generating $CLI_DIR/config (Alire project config)"
   ( cd "$CLI_DIR" && alr build --stop-after=generation >/dev/null )
fi

# Emit into a scratch file, then compare or move it into place.  The
# scratch file lives next to the target so the final `mv` is atomic.
SCRATCH="$(mktemp "$CLI_DIR/$POT_REL.XXXXXX")"
trap 'rm -f "$SCRATCH"' EXIT

( cd "$CLI_DIR" && alr exec -- "$BIN" -P "$GPR" --base-dir . -o "$SCRATCH" )

if [[ "$MODE" == "check" ]]; then
   if [[ ! -f "$POT" ]]; then
      echo "regen_pot.sh: committed catalogue missing: ${POT#"$REPO_ROOT/"}" >&2
      exit 1
   fi
   if cmp -s "$SCRATCH" "$POT"; then
      echo "regen_pot.sh: ${POT#"$REPO_ROOT/"} is up to date"
      exit 0
   fi
   echo "regen_pot.sh: DRIFT — ${POT#"$REPO_ROOT/"} differs from a fresh emission:" >&2
   diff -u "$POT" "$SCRATCH" >&2 || true
   exit 1
fi

mv "$SCRATCH" "$POT"
echo "regen_pot.sh: wrote ${POT#"$REPO_ROOT/"}"
