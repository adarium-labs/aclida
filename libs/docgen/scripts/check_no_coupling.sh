#!/usr/bin/env bash
# =============================================================================
#  check_no_coupling.sh - One-way dependency arrow check (dogfooding)
#
#  Part of the aclida_docgen tool crate (MAN-PAGE-GEN).
#  Req coverage: REQ-MAN-002 / REQ-MKDN-001 (amended by ADR-0028), in service
#  of FUNC-MAN-003.
#
#  Since ADR-0028 the tool crate `libs/docgen` DEPENDS on `aclida_cli` and
#  authors its own command-line surface with the framework (dogfooding).  The
#  invariant is therefore the DIRECTION of the arrow, not its absence:
#
#      docgen -> cli     (allowed, required, declared in docgen's manifest)
#      cli    -> docgen  (FORBIDDEN: would close a cycle)
#
#  Four enforcement layers:
#    1. POSITIVE project level: the docgen .gpr MUST declare the aclida_cli
#       import (the dogfooding edge).
#    2. REVERSE project level: NO .gpr under libs/cli, libs/common or meta/
#       contains a `with "aclida_docgen` line.
#    3. REVERSE ALI level (opt-in, --built): after a CLI build, grep every ALI
#       file under libs/cli/obj for aclida-docgen dependency records (GNAT
#       writes one line per with-clause into the .ali file).  Any hit FAILS.
#    4. SCHEMA-ONLY DATA PATH (opt-in, --built): in the docgen build tree, only
#       the command-line surface units (Options, Command, Command_Handlers)
#       may carry an Aclida.CLI with-record; a reader / model / renderer /
#       writer unit that withs Aclida.CLI.* FAILS (REQ-MAN-002).
#
#  Usage:
#      scripts/check_no_coupling.sh           # gpr checks only (no build)
#      scripts/check_no_coupling.sh --built   # also check libs/cli/obj and
#                                             # libs/docgen/obj ALI files (run
#                                             # AFTER alr build in both crates)
#  Exit codes:
#      0  the arrow is one-way and the data path is CLI-free
#      1  a violation was detected (or build artifacts requested but missing)
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRATE_DIR="$(cd "${HERE}/.." && pwd)"
REPO_ROOT="$(cd "${CRATE_DIR}/../.." && pwd)"

Docgen_With_Cli="with\s+\"aclida_cli"
Forbidden_With_Docgen="with\s+\"aclida_docgen"
Forbidden_Ali_Docgen='aclida[._-]docgen'

# --- enumeration helpers ----------------------------------------------------
# Collect `find "$@"` output into the array named by $1.  Enumeration errors
# (missing root, unreadable directory, I/O failure) are reported and turned
# into a non-zero return instead of a silently short list.
Collect_Find_Into () {
  local __name="$1"; shift
  local __out __err __status=0 __line
  __out="$(mktemp)"; __err="$(mktemp)"
  find "$@" >"${__out}" 2>"${__err}" || __status=$?
  if (( __status != 0 )); then
    echo "check_no_coupling: enumeration failed (find exit ${__status}):" >&2
    sed 's/^/    /' "${__err}" >&2
    rm -f "${__out}" "${__err}"
    return 1
  fi
  eval "$__name=()"
  while IFS= read -r __line; do
    eval "$__name+=($(printf '%q' "$__line"))"
  done <"${__out}"
  rm -f "${__out}" "${__err}"
  return 0
}

# NUL-delimited variant for ALI files (names may contain spaces).
Collect_Find0_Into () {
  local __name="$1"; shift
  local __out __err __status=0 __entry
  __out="$(mktemp)"; __err="$(mktemp)"
  find "$@" -print0 >"${__out}" 2>"${__err}" || __status=$?
  if (( __status != 0 )); then
    echo "check_no_coupling: enumeration failed (find exit ${__status}):" >&2
    sed 's/^/    /' "${__err}" >&2
    rm -f "${__out}" "${__err}"
    return 1
  fi
  eval "$__name=()"
  while IFS= read -r -d '' __entry; do
    eval "$__name+=($(printf '%q' "$__entry"))"
  done <"${__out}"
  rm -f "${__out}" "${__err}"
  return 0
}

# --- 1. Positive twin: docgen MUST depend on cli (dogfooding) ---------------
Check_Docgen_Withs_Cli () {
  local Gpr="${CRATE_DIR}/aclida_docgen.gpr"
  local GStatus=0
  grep -Eq "${Docgen_With_Cli}" "${Gpr}" || GStatus=$?
  if (( GStatus > 1 )); then
    echo "check_no_coupling: cannot scan ${Gpr} (grep exit ${GStatus})." >&2
    return 1
  fi
  if (( GStatus == 0 )); then
    echo "ok (project level): ${Gpr} withs aclida_cli (dogfooding, ADR-0028)"
    return 0
  fi
  echo "MISSING COUPLING (project level): ${Gpr} does not with aclida_cli.gpr" >&2
  return 1
}

# --- 2. Reverse edge at project level: cli/common/meta must never with docgen
Check_No_Reverse_Gpr () {
  local Hits=0 Gpr
  local Gprs=()
  Collect_Find_Into Gprs "${REPO_ROOT}/libs/cli" "${REPO_ROOT}/libs/common" \
    "${REPO_ROOT}/meta" -type f -name '*.gpr' || return 1
  if (( ${#Gprs[@]} > 0 )); then
    for Gpr in "${Gprs[@]}"; do
      case "${Gpr}" in
        */alire/cache/*) continue ;;
      esac
      local GStatus=0
      grep -Eq "${Forbidden_With_Docgen}" "${Gpr}" || GStatus=$?
      if (( GStatus > 1 )); then
        echo "check_no_coupling: cannot scan ${Gpr} (grep exit ${GStatus})." >&2
        return 1
      fi
      if (( GStatus == 0 )); then
        echo "COUPLING VIOLATION (project level): ${Gpr} withs aclida_docgen.gpr" >&2
        grep -n 'aclida_docgen' "${Gpr}" >&2
        Hits=$((Hits + 1))
      fi
    done
  fi
  if [[ ${Hits} -gt 0 ]]; then
    echo "check_no_coupling: the cli/common/meta closure withs aclida_docgen." >&2
    return 1
  fi
  echo "ok (project level): no cli/common/meta gpr withs aclida_docgen"
  return 0
}

# --- 3. Reverse edge at ALI level: no CLI object depends on docgen units ----
Check_Ali_Tree () {
  local Obj_Dir="$1"
  local Hits=0 Ali
  local Ali_Files=()
  Collect_Find0_Into Ali_Files "${Obj_Dir}" -type f -name '*.ali' || return 1
  if (( ${#Ali_Files[@]} == 0 )); then
    echo "check_no_coupling: no *.ali artifacts under ${Obj_Dir}; run alr build in libs/cli first." >&2
    return 1
  fi
  for Ali in "${Ali_Files[@]}"; do
    if [[ ! -r "${Ali}" ]]; then
      echo "check_no_coupling: ALI artifact is not readable: ${Ali}" >&2
      return 1
    fi
    local GStatus=0
    grep -Eqi "(^|[[:space:]])${Forbidden_Ali_Docgen}([._-]|$)" "${Ali}" || GStatus=$?
    if (( GStatus > 1 )); then
      echo "check_no_coupling: cannot scan ${Ali} (grep exit ${GStatus})." >&2
      return 1
    fi
    if (( GStatus == 0 )); then
      echo "COUPLING VIOLATION (ALI level): ${Ali}" >&2
      grep -Eni "${Forbidden_Ali_Docgen}" "${Ali}" | sed 's/^/    /' >&2
      Hits=$((Hits + 1))
    fi
  done
  if [[ ${Hits} -gt 0 ]]; then
    echo "check_no_coupling: ${Hits} CLI ALI file(s) depend on aclida_docgen units." >&2
    return 1
  fi
  echo "ok (ALI level): no aclida_docgen dependency under ${Obj_Dir}"
  return 0
}

# --- 4. Schema-only data path: only the CLI surface units with Aclida.CLI ----
Allowed_Cli_Clients='^aclida_docgen-(options|command|command_handlers)\.ali$'

Check_Data_Path_Ali () {
  local Obj_Dir="$1"
  local Hits=0 Ali
  local Ali_Files=()
  Collect_Find0_Into Ali_Files "${Obj_Dir}" -type f -name 'aclida_docgen*.ali' || return 1
  if (( ${#Ali_Files[@]} == 0 )); then
    echo "check_no_coupling: no aclida_docgen*.ali artifacts under ${Obj_Dir}; run alr build in libs/docgen first." >&2
    return 1
  fi
  for Ali in "${Ali_Files[@]}"; do
    if [[ ! -r "${Ali}" ]]; then
      echo "check_no_coupling: ALI artifact is not readable: ${Ali}" >&2
      return 1
    fi
    local GStatus=0
    grep -Eq '^W aclida\.cli[.%]' "${Ali}" || GStatus=$?
    if (( GStatus > 1 )); then
      echo "check_no_coupling: cannot scan ${Ali} (grep exit ${GStatus})." >&2
      return 1
    fi
    if (( GStatus == 0 )) && ! [[ "$(basename "${Ali}")" =~ ${Allowed_Cli_Clients} ]]; then
      echo "COUPLING VIOLATION (data path): ${Ali} withs Aclida.CLI.*" >&2
      grep -E '^W aclida\.cli[.%]' "${Ali}" | sed 's/^/    /' >&2
      Hits=$((Hits + 1))
    fi
  done
  if [[ ${Hits} -gt 0 ]]; then
    echo "check_no_coupling: ${Hits} data-path unit(s) depend on Aclida.CLI (REQ-MAN-002)." >&2
    return 1
  fi
  echo "ok (data path): only the CLI surface units with Aclida.CLI under ${Obj_Dir}"
  return 0
}

Status=0

# --- 1. Project files -------------------------------------------------------
Check_Docgen_Withs_Cli || Status=1
Check_No_Reverse_Gpr   || Status=1

# --- 2. Built artifacts (opt-in) --------------------------------------------
if [[ "${1:-}" == "--built" ]]; then
  #  CLI crate build tree (the side that must never see docgen).
  if [[ -d "${REPO_ROOT}/libs/cli/obj" ]]; then
    Check_Ali_Tree "${REPO_ROOT}/libs/cli/obj" || Status=1
  else
    echo "check_no_coupling: libs/cli/obj missing - run alr build in libs/cli first." >&2
    Status=1
  fi
  #  Tool crate build tree (the data path must stay CLI-free).
  if [[ -d "${CRATE_DIR}/obj" ]]; then
    Check_Data_Path_Ali "${CRATE_DIR}/obj" || Status=1
  else
    echo "check_no_coupling: ${CRATE_DIR}/obj missing - run alr build in libs/docgen first." >&2
    Status=1
  fi
fi

if [[ ${Status} -eq 0 ]]; then
  echo "check_no_coupling: PASS (one-way docgen -> cli arrow holds; ADR-0028)."
fi
exit ${Status}
