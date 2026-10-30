#!/usr/bin/env bash
# ci_tools.sh
# Install the CI's non-compiler tools into a repo-local prefix and verify what
# landed there, so the expensive part of the install can be cached.
#
# Why a local prefix. `alr install <tool>` builds the tool AND its whole Alire
# closure. For gnatformat that closure is AdaSAT, gnatcoll, Libadalang, Langkit
# and GPR2 — tens of minutes of OCaml and Ada work per run, which is why the
# gnatformat drift check is the most expensive job per unit of actual work.
# Installing into a dedicated prefix (`.ci-tools`, git-ignored) makes those
# binaries and libraries an ordinary cache entry: keyed on the pinned versions
# and the toolchain, restored into the next run, no recompilation.
#
# gnatcov and bbt are cheap by comparison (a prebuilt binary archive and one
# small crate), but they go through the same prefix so the cache entry is one
# directory and their versions are pinned the same way.
#
# Why pin. `alr install gnatformat` resolves the newest matching release, so
# the closure (and therefore the cache) would drift whenever upstream
# publishes. The pins below are the versions validated with this repository;
# bump one only with a green `format-check` / `report` run.
#
# The toolchain itself stays where setup-alire puts it: this prefix holds
# tools, not compilers.
#
# Environment:
#   CI_TOOLS_PREFIX   install prefix (default <repo>/.ci-tools)
#   ALR               alr command (default: alr -n)
#
# Usage:
#   tools/ci/ci_tools.sh install gnatformat
#   tools/ci/ci_tools.sh install gnatcov
#   tools/ci/ci_tools.sh install bbt
#   tools/ci/ci_tools.sh path            print <prefix>/bin
#
# Exit codes: 0 the tool is installed and executable; 1 alr failed or the
# binary is missing; 2 invalid invocation.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PREFIX="${CI_TOOLS_PREFIX:-$ROOT/.ci-tools}"
ALR="${ALR:-alr -n}"

# The validated tool versions. `gnatcov` is a prebuilt binary archive (a
# download, not a build) and `bbt` is one small Ada crate; only `gnatformat`
# compiles the Libadalang/Langkit/GPR2 closure, which is the cost worth caching.
tool_spec () {
   case "$1" in
      gnatformat) printf '%s' 'gnatformat=26.0.0' ;;
      gnatcov)    printf '%s' 'gnatcov=26.2.1' ;;
      bbt)        printf '%s' 'bbt=0.3.0' ;;
      *) return 1 ;;
   esac
}

install_tool () {
   local tool="$1" spec
   spec="$(tool_spec "$tool")" || {
      echo "ci_tools: unknown tool '$tool' (gnatformat, gnatcov, bbt)" >&2
      return 2
   }
   mkdir -p "$PREFIX"
   # A restored prefix already holds the tool and its libraries; reinstalling
   # would rebuild the closure, which is the cost this exists to avoid.
   if [ -x "$PREFIX/bin/$tool" ]; then
      echo "ci_tools: $tool already present in $PREFIX/bin (cache hit)"
      return 0
   fi
   echo "ci_tools: installing $spec into $PREFIX"
   # shellcheck disable=SC2086  # $ALR is a command plus default switches
   $ALR install --prefix="$PREFIX" "$spec"
   if [ ! -x "$PREFIX/bin/$tool" ]; then
      echo "ci_tools: $spec installed but $PREFIX/bin/$tool is missing" >&2
      return 1
   fi
   echo "ci_tools: $tool ready ($("$PREFIX/bin/$tool" --version 2>&1 | head -1 || true))"
}

case "${1:-}" in
   install)
      shift
      [ $# -gt 0 ] || { echo "ci_tools: install needs a tool name" >&2; exit 2; }
      for t in "$@"; do install_tool "$t"; done
      ;;
   path) printf '%s\n' "$PREFIX/bin" ;;
   *) sed -n '2,32p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
