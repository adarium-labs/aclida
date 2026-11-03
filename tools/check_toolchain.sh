#!/usr/bin/env bash
# check_toolchain.sh
# Check the toolchain each crate RESOLVES against the crate's policy
# (tools/toolchain.expected). Two scoped policies:
#
#   * library-family crates (every alire.toml under libs/: the libraries, their
#     tests, their examples/* and any other, e.g. docgen): a supported compiler
#     RANGE, floor GNAT 15 (llr_39_nfr.5); 16.1.0, 15.1.2 and 15.2.1 are validated.
#   * pinned-solution crates (engine/ada_tracer, tools/i18n_extract): the exact
#     gnat_native their policy key pins (pinned_gnat_native_<dir name>; the
#     tracer 15.1.2, i18n_extract 15.2.1, KI-042).
#
# The repository must not depend on the operator's machine-global Alire
# selection (`alr toolchain --select`): this script asks Alire what the crate
# itself resolves (`alr show --solve`) and compares that. `--global` prints the
# global selection as information only and never fails. See KI-042.
#
# Closure rule (doctor only): the library-family crates share build artifacts
# (obj/, lib/), and Alire solves ONE compiler per closure, so they must all
# resolve the same gnat_native. `--all` fails when they do not; the build-path
# prerequisite (`--libs`) is per-crate policy only, because closure consistency
# is a diagnostic, not a build gate.
#
# Probe: `alr -n show --solve` in the crate directory, reading
# `gnat=<version> (gnat_native)` from the solution section. It is the exact
# Alire crate version (unlike `gnat --version`, which reports the underlying
# GCC 15.0.1 for the gnat_native 15.1.2 toolchain) and is read-only; with a
# solution present it costs ~0.1 s, ~2 s on a first solve.
#
# Usage:
#   tools/check_toolchain.sh --libs DIR      # floor policy for one library crate
#   tools/check_toolchain.sh --pinned DIR    # exact policy for one pinned crate
#   tools/check_toolchain.sh --all           # every libs/** crate + tracer + i18n
#   tools/check_toolchain.sh --global        # print the global selection (info)
#   tools/check_toolchain.sh --expected-file FILE   # override the policy file
#
# Environment (tests; never used to change any state):
#   ACLIDA_TOOLCHAIN_RESOLVED          override the version for every crate
#   ACLIDA_TOOLCHAIN_RESOLVED_<KEY>    override one crate; <KEY> is the crate
#                                      directory upper-cased with every
#                                      non-alphanumeric replaced by '_'
#                                      (libs/cli/tests -> LIBS_CLI_TESTS)
#   ACLIDA_TOOLCHAIN_GLOBAL            override the global-selection version
#
# Exit codes: 0 every checked crate is in policy (and, under `--all`, the
# library family is consistent); 1 a crate is out of policy, `alr` is missing,
# a crate resolves nothing, or the library family is inconsistent; 2 invalid
# invocation or an unreadable policy file.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXPECTED_FILE="$REPO_ROOT/tools/toolchain.expected"
RESOLVE_ERROR=""

read_expected () {
   sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*([^[:space:]#]+).*/\1/p" "$EXPECTED_FILE" | head -1
}

declare -a CHECKS=()          # entries "libs|DIR" or "pinned|DIR"
declare -a LIB_DIRS=()        # library-family crates, in checked order
declare -A LIB_VERSIONS=()    # dir -> resolved version
want_global=0
check_closure=0

# Every library-family manifest under libs/ (the libraries, their tests, their
# examples/* and any other), excluding Alire's own alire/ cache directories.
append_all_checks () {
   local manifest dir
   while IFS= read -r manifest; do
      dir="${manifest%/alire.toml}"
      CHECKS+=("libs|${dir#"$REPO_ROOT"/}")
   done < <(find "$REPO_ROOT/libs" -name alire.toml -not -path '*/alire/*' | sort)
   CHECKS+=("pinned|engine/ada_tracer")
   CHECKS+=("pinned|tools/i18n_extract")
}

while (( $# > 0 )); do
   case "$1" in
      --expected-file)
         if [[ $# -lt 2 ]]; then
            echo "check_toolchain: --expected-file needs a path" >&2
            exit 2
         fi
         EXPECTED_FILE="$2"
         shift 2
         ;;
      --libs)
         if [[ $# -lt 2 ]]; then
            echo "check_toolchain: --libs needs a crate directory" >&2
            exit 2
         fi
         CHECKS+=("libs|$2")
         shift 2
         ;;
      --pinned)
         if [[ $# -lt 2 ]]; then
            echo "check_toolchain: --pinned needs a crate directory" >&2
            exit 2
         fi
         CHECKS+=("pinned|$2")
         shift 2
         ;;
      --all)
         append_all_checks
         check_closure=1
         shift
         ;;
      --global)
         want_global=1
         shift
         ;;
      -h | --help)
         sed -n '2,50p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
         exit 0
         ;;
      *)
         echo "check_toolchain: unknown argument $1" >&2
         exit 2
         ;;
   esac
done

if (( ${#CHECKS[@]} == 0 )) && (( want_global == 0 )); then
   echo "check_toolchain: nothing to check (use --libs DIR, --pinned DIR, --all or --global)" >&2
   exit 2
fi

if [[ ! -r "$EXPECTED_FILE" ]]; then
   echo "check_toolchain: policy file not readable: $EXPECTED_FILE" >&2
   exit 2
fi

libs_floor="$(read_expected libs_min_gnat_major)"
if [[ -z "$libs_floor" ]]; then
   echo "check_toolchain: $EXPECTED_FILE must define libs_min_gnat_major" >&2
   exit 2
fi

# Environment-variable key for the per-crate override of a crate directory.
override_key () {
   printf '%s' "$1" | tr '[:lower:]' '[:upper:]' | tr -c 'A-Z0-9' '_'
}

# Resolve a crate's gnat_native through its own Alire solution. Echoes the
# version and returns 0; 2 when `alr` is missing; 3 when the solve fails or
# resolves no gnat_native (the first line of alr's error lands in RESOLVE_ERROR).
resolve_crate () {
   local dir="$1" abs out version per_var
   RESOLVE_ERROR=""
   per_var="ACLIDA_TOOLCHAIN_RESOLVED_$(override_key "$dir")"
   if [[ -n "${!per_var:-}" ]]; then
      printf '%s\n' "${!per_var}"
      return 0
   fi
   if [[ -n "${ACLIDA_TOOLCHAIN_RESOLVED:-}" ]]; then
      printf '%s\n' "$ACLIDA_TOOLCHAIN_RESOLVED"
      return 0
   fi
   command -v alr >/dev/null 2>&1 || return 2
   abs="$dir"
   [[ "$abs" = /* ]] || abs="$REPO_ROOT/$abs"
   if ! out="$(cd "$abs" 2>/dev/null && alr -n show --solve 2>&1)"; then
      RESOLVE_ERROR="$(printf '%s\n' "$out" | head -1)"
      return 3
   fi
   version="$(
      printf '%s\n' "$out" | sed -n \
         '/Dependencies (solution)/,/Dependencies (graph)/ { s/^[[:space:]]*gnat=\([^[:space:]]*\)[[:space:]]*(gnat_native).*/\1/p; }' |
         head -1
   )"
   if [[ -z "$version" ]]; then
      RESOLVE_ERROR="$(printf '%s\n' "$out" | head -1)"
      return 3
   fi
   printf '%s\n' "$version"
}

# Global selection, information only. 2 when `alr` is missing; 3 when none.
resolve_global () {
   local out version
   if [[ -n "${ACLIDA_TOOLCHAIN_GLOBAL:-}" ]]; then
      printf '%s\n' "$ACLIDA_TOOLCHAIN_GLOBAL"
      return 0
   fi
   command -v alr >/dev/null 2>&1 || return 2
   out="$(alr toolchain 2>&1)" || return 3
   version="$(printf '%s\n' "$out" | awk '$1 == "gnat_native" && $3 == "Default" { print $2; exit }')"
   [[ -n "$version" ]] || return 3
   printf '%s\n' "$version"
}

check_one () {
   local policy="$1" dir="$2" version status=0
   version="$(resolve_crate "$dir")" || status=$?
   if (( status == 2 )); then
      printf 'toolchain: FAIL — alr not found on PATH; cannot resolve %s\n' "$dir" >&2
      return 1
   elif (( status == 3 )); then
      printf 'toolchain: FAIL — nothing resolved for %s (the solve failed: %s)\n' \
         "$dir" "${RESOLVE_ERROR:-no output}" >&2
      return 1
   fi

   if [[ "$policy" == "libs" ]]; then
      local major="${version%%.*}"
      if [[ "$major" =~ ^[0-9]+$ ]] && (( major >= libs_floor )); then
         printf 'toolchain: OK   — %-40s gnat_native %-8s (library policy: GNAT major >= %s)\n' \
            "$dir" "$version" "$libs_floor"
         LIB_DIRS+=("$dir")
         LIB_VERSIONS["$dir"]="$version"
         return 0
      fi
      printf 'toolchain: FAIL — %s resolves gnat_native %s, outside the library policy (GNAT major >= %s)\n' \
         "$dir" "$version" "$libs_floor" >&2
      printf 'toolchain:       the library crates support GNAT %s or newer (tools/toolchain.expected; KI-042)\n' \
         "$libs_floor" >&2
      printf 'toolchain:       advice: install/select a GNAT %s+ compiler (e.g. alr toolchain --select gnat_native=16.1.0)\n' \
         "$libs_floor" >&2
      return 1
   fi

   # pinned: each pinned crate has its own key, pinned_gnat_native_<crate dir name>
   local key="pinned_gnat_native_$(basename "$dir")" pinned
   pinned="$(read_expected "$key")"
   if [[ -z "$pinned" ]]; then
      printf 'toolchain: FAIL — %s has no %s in %s (KI-042)\n' "$dir" "$key" "$EXPECTED_FILE" >&2
      return 1
   fi
   if [[ "$version" == "$pinned" ]]; then
      printf 'toolchain: OK   — %-40s gnat_native %-8s (pinned-solution policy: = %s)\n' \
         "$dir" "$version" "$pinned"
      return 0
   fi
   printf 'toolchain: FAIL — %s resolves gnat_native %s, expected the pinned %s\n' "$dir" "$version" "$pinned" >&2
   printf 'toolchain:       this crate pins gnat/gnat_native = "%s" (tools/toolchain.expected; KI-042)\n' "$pinned" >&2
   printf 'toolchain:       advice: restore the pin and re-solve (cd %s && alr update), then gmake check-tracer-solution\n' \
      "$dir" >&2
   return 1
}

# Doctor-only: the library family shares build artifacts, so every crate of it
# must resolve the same gnat_native (Alire solves one compiler per closure).
check_closure_consistency () {
   local dir version distinct=() v
   declare -A seen=()
   for dir in "${LIB_DIRS[@]}"; do
      v="${LIB_VERSIONS[$dir]}"
      if [[ -z "${seen[$v]:-}" ]]; then
         seen["$v"]=1
         distinct+=("$v")
      fi
   done
   (( ${#distinct[@]} > 1 )) || return 0

   printf 'toolchain: FAIL — the library family resolves %d different gnat_native versions, but the crates share build artifacts (obj/, lib/) and Alire solves ONE compiler per closure\n' \
      "${#distinct[@]}" >&2
   for dir in "${LIB_DIRS[@]}"; do
      printf 'toolchain:       %-40s -> %s\n' "$dir" "${LIB_VERSIONS[$dir]}" >&2
   done
   printf 'toolchain:       advice: choose one version and re-solve the lagging crates (cd <dir> && alr update); doctor only reports this, the build path is per-crate\n' >&2
   return 1
}

rc=0

if (( want_global )); then
   global_status=0
   global_version="$(resolve_global)" || global_status=$?
   case "$global_status" in
      0) printf 'toolchain: info — global selection gnat_native %s (information only)\n' "$global_version" ;;
      2) printf 'toolchain: info — alr not found on PATH; global selection unknown\n' >&2 ;;
      3) printf 'toolchain: info — no global gnat_native selection\n' >&2 ;;
   esac
fi

for spec in "${CHECKS[@]}"; do
   check_one "${spec%%|*}" "${spec#*|}" || rc=1
done

if (( check_closure )); then
   check_closure_consistency || rc=1
fi

exit "$rc"
