#!/usr/bin/env bash
# prove.sh
# Run GNATprove over the Aclida crates, one crate at a time, on their own
# sources only (KI-039).
#
# Each library is proved with --no-subprojects: the units of the crate are
# analysed, its dependencies are read for their contracts but not proved.
# Third-party code in the closure (vss_text through anystrings) is not
# SPARK-legal and is not ours to prove; proving the whole closure from
# libs/cli stops on it.
#
# Usage:
#   tools/prove.sh                   prove every crate below, in dependency
#                                    order
#   tools/prove.sh CRATE...          prove only these crates (directory names
#                                    under libs/, e.g. style cli)
#   tools/prove.sh -- ARGS...        pass ARGS to gnatprove (e.g. --mode=check)
#
# GNATprove comes from the crate's Alire environment (`alr exec`). Its report
# per crate is obj/<STRING_TYPE>/gnatprove/gnatprove.out (path given by the
# project's Object_Dir).
#
# Known: libs/cli does not pass yet (SPARK legality errors in several units,
# KI-039); the other crates do.
#
# Exit codes: 0 every requested crate proved without error; 1 a crate failed;
# 2 invalid invocation.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ALL_CRATES=(common style reflow layout aclida_terminal docgen cli)

#  Project file of a crate (empty for an unknown crate).
project_of() {
   case "$1" in
      common) echo aclida_common.gpr ;;
      style) echo aclida_style.gpr ;;
      reflow) echo aclida_reflow.gpr ;;
      layout) echo aclida_layout.gpr ;;
      aclida_terminal) echo aclida_terminal.gpr ;;
      docgen) echo aclida_docgen.gpr ;;
      cli) echo aclida_cli.gpr ;;
   esac
}

CRATES=()
PROVE_ARGS=()
while [ $# -gt 0 ]; do
   case "$1" in
      --)
         shift
         PROVE_ARGS=("$@")
         break
         ;;
      -h | --help)
         sed -n '2,27p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
         exit 0
         ;;
      *)
         if [ -z "$(project_of "$1")" ]; then
            echo "prove.sh: unknown crate '$1' (known: ${ALL_CRATES[*]})" >&2
            exit 2
         fi
         CRATES+=("$1")
         shift
         ;;
   esac
done
[ ${#CRATES[@]} -eq 0 ] && CRATES=("${ALL_CRATES[@]}")

#  GNATprove recurses deeply on large units and the vss examples need a large
#  main-thread stack (KI-037); try to raise the soft limit through the shared
#  helper.  Proof is not fatal without it: warn and continue (the tolerant
#  entry point), unlike the e2e / backends scripts.
# shellcheck source=tools/stack_limit.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/stack_limit.sh"
aclida_warn_stack

FAILED=()
for crate in "${CRATES[@]}"; do
   echo "=== $crate"
   #  Each crate's project imports config/<crate>_config.gpr, which Alire
   #  GENERATES and git ignores: on a fresh checkout gnatprove aborts with
   #  "imported project file ... not found" before analysing anything. Generate
   #  it when missing (what `make generate-config` does; no compilation).
   config="$REPO_ROOT/libs/$crate/config/$(project_of "$crate" | sed 's/\.gpr$/_config.gpr/')"
   if [ ! -f "$config" ]; then
      ( cd "$REPO_ROOT/libs/$crate" && alr build --stop-after=generation >/dev/null )
   fi
   if (cd "$REPO_ROOT/libs/$crate" &&
      alr exec -- gnatprove -P "$(project_of "$crate")" --no-subprojects ${PROVE_ARGS[@]+"${PROVE_ARGS[@]}"}); then
      echo "ok    $crate"
   else
      echo "FAIL  $crate"
      FAILED+=("$crate")
   fi
done

echo "=== summary"
if [ ${#FAILED[@]} -eq 0 ]; then
   echo "all proved: ${CRATES[*]}"
   exit 0
fi
echo "failed: ${FAILED[*]}"
exit 1
