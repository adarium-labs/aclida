#!/usr/bin/env bash
# =============================================================================
#  check_no_coupling.sh - Schema-only decoupling closure check
#
#  Part of the aclida_docgen tool crate (MAN-PAGE-GEN).
#  Req coverage: REQ-MAN-002 (no Aclida.CLI.* imports; automatically
#  verifiable dependency closure), in service of FUNC-MAN-003.
#
#  Two enforcement layers (tech spec section 10.5):
#    1. PROJECT level: neither libs/docgen/aclida_docgen.gpr nor
#       libs/docgen/tests/aclida_docgen_tests.gpr contains a `with "aclida_cli`
#       line (so Aclida.CLI.* units are not even compilable from here).
#    2. ALI level: after a build, grep every ALI file under the tool's and
#       the tests' obj/ directories for Aclida-CLI dependency records
#       (GNAT writes one line per with-clause into the .ali file).  Any
#       hit FAILS the run naming the offending unit.
#
#  Usage:
#      scripts/check_no_coupling.sh           # gpr check only (no build)
#      scripts/check_no_coupling.sh --built   # also check obj/**/*.ali
#                                             # (run AFTER alr build)
#  Exit codes:
#      0  no coupling detected
#      1  coupling detected (or build artifacts requested but missing)
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRATE_DIR="$(cd "${HERE}/.." && pwd)"

Check_Gpr () {
  local Gpr="$1"
  if grep -Eq 'with\s+"aclida_cli' "${Gpr}"; then
    echo "COUPLING VIOLATION (project level): ${Gpr} withs aclida_cli.gpr" >&2
    grep -n 'aclida_cli' "${Gpr}" >&2
    return 1
  fi
  echo "ok (project level): ${Gpr} has no aclida_cli with-line"
  return 0
}

Check_Ali_Tree () {
  local Obj_Dir="$1"
  local Hits=0
  #  GNAT ALI with-clause dependency records name units in dash form
  #  (aclida-cli-argument...); the dotted form guards exotic toolings.
  while IFS= read -r -d '' Ali; do
    if grep -Eqi '(^|[[:space:]])aclida[._-]cli[._-]' "${Ali}"; then
      echo "COUPLING VIOLATION (ALI level): ${Ali}" >&2
      grep -Eni 'aclida[._-]cli[._-]' "${Ali}" | sed 's/^/    /' >&2
      Hits=$((Hits + 1))
    fi
  done < <(find "${Obj_Dir}" -name '*.ali' -print0 2>/dev/null)
  if [[ ${Hits} -gt 0 ]]; then
    echo "check_no_coupling: ${Hits} ALI file(s) depend on Aclida CLI units." >&2
    return 1
  fi
  echo "ok (ALI level): no Aclida CLI dependency under ${Obj_Dir}"
  return 0
}

Status=0

# --- 1. Project files -------------------------------------------------------
Check_Gpr "${CRATE_DIR}/aclida_docgen.gpr"              || Status=1
Check_Gpr "${CRATE_DIR}/tests/aclida_docgen_tests.gpr"  || Status=1

# --- 2. Built artifacts (opt-in) --------------------------------------------
if [[ "${1:-}" == "--built" ]]; then
  if [[ -d "${CRATE_DIR}/obj" ]]; then
    Check_Ali_Tree "${CRATE_DIR}/obj" || Status=1
  else
    echo "check_no_coupling: ${CRATE_DIR}/obj missing - run alr build first." >&2
    Status=1
  fi
  if [[ -d "${CRATE_DIR}/tests/obj" ]]; then
    Check_Ali_Tree "${CRATE_DIR}/tests/obj" || Status=1
  else
    echo "check_no_coupling: ${CRATE_DIR}/tests/obj missing - build tests first." >&2
    Status=1
  fi
fi

if [[ ${Status} -eq 0 ]]; then
  echo "check_no_coupling: PASS (aclida-doc is schema-only; REQ-MAN-002 holds)."
fi
exit ${Status}
