#!/usr/bin/env bash
# Regenerate the README/forum recordings in docs/assets/ from the showcase_app
# example with VHS (https://github.com/charmbracelet/vhs; needs ttyd + ffmpeg).
#   tools/gen_assets.sh            # all tapes
#   tools/gen_assets.sh help       # docs/assets/tapes/help.tape only
#   tools/gen_assets.sh --build    # rebuild showcase_app first
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export ACLIDA_ROOT="$ROOT"
cd "$ROOT"
if [[ "${1:-}" == "--build" ]]; then
   shift
   (cd libs/cli/examples/showcase_app && alr build)
fi
[[ -x libs/cli/examples/showcase_app/bin/showcase_app ]] ||
   { echo "build showcase_app first (--build)" >&2; exit 1; }
if (($# == 0)); then set -- $(basename -s .tape docs/assets/tapes/[a-z]*.tape | grep -vx common); fi
for t in "$@"; do vhs "docs/assets/tapes/$t.tape"; done
