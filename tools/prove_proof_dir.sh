#!/usr/bin/env bash
# prove_proof_dir.sh CRATE
# Print the proof result directory of CRATE for the backend in force (STRING_TYPE,
# ANYSTRING_WIDE_ENV_ENCODING). Exit 1 when it does not exist, 2 on a bad invocation.
# Used by the Makefile targets that read proof results; never searches obj/.
set -uo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=tools/prove_lib.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/prove_lib.sh"
if [ $# -ne 1 ] || ! prove_is_crate "$1"; then
   echo "usage: prove_proof_dir.sh CRATE (${PROVE_CRATES[*]})" >&2
   exit 2
fi
prove_require_proof_dir "$REPO_ROOT" "$1"
