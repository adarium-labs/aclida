#!/bin/bash

# lint_messages.sh
# Runs the SimpleEnglish linter on the framework msgids (libs/cli/po/aclida_cli.pot).
# Warning only: prints the hits and exits with 0 (KI-005, docs/contributing/diagnostic-messages.md).

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
POT="${1:-$ROOT/libs/cli/po/aclida_cli.pot}"

python3 "$ROOT/tools/ste_lint/lint_pot.py" "$POT"
