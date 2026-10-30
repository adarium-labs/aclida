#!/usr/bin/env bash
# run_e2e.sh
# Run the end-to-end bbt scenarios (KI-010, layer 3) over the real binaries.
#
# Scenarios live next to the program they drive:
#   libs/<lib>/examples/<example>/tests/*.md   run in libs/<lib>/examples/<example>
#   libs/docgen/tests/e2e/*.md                  run in libs/docgen (aclida-doc)
# Each scenario runs its commands in that directory (bbt --exec_dir), so it
# calls its program as ./bin/<name>.
#
# Usage:
#   tools/run_e2e.sh                     build, then run every scenario on the
#                                        current backend (STRING_TYPE, default
#                                        standard)
#   tools/run_e2e.sh --all-backends      same on the five anystrings backends
#                                        (one object tree per backend; the
#                                        programs are relinked when the
#                                        backend changes; a crate
#                                        that pins STRING_TYPE in its manifest
#                                        runs on that backend only)
#   tools/run_e2e.sh --no-build          run against the binaries in place
#   tools/run_e2e.sh FILTER...           only the scenario directories whose
#                                        path contains one of the FILTERs
#                                        (e.g. showcase_app docgen)
#
# bbt 0.3.0 (Alire crate `bbt`): taken from $BBT, else from PATH, else from
# ~/.alire/bin (`alr install bbt=0.3.0`). Its limits are covered by the
# in-process layer (libs/cli/tests, Aclida_Captured_Run_Tests): stderr is
# merged into the output and only error / no error is checked. A scenario
# that needs an exact exit code or an environment variable runs its command
# through `sh -c "...; echo exit: $?"` / `env VAR=value ...`.
# Matching is exact on blanks and casing (`--exact_match --ignore_blank_lines`;
# bbt's default "human match" also ignores runs of blanks and casing). Blank
# lines stay ignored: under exact match bbt 0.3.0 fails a multi-line
# `output contains` whose block holds a blank line. A scenario that checks a
# blank line pipes a window of the output through `sed 's/^/|/'`.
#
# Exit codes: 0 all scenarios passed; 1 a build or a scenario failed;
# 2 invalid invocation or bbt not found.

set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ALL_BACKENDS=(standard wide_string wide_wide_string vss uxstring)

# KI-037: the vss example binaries need a large main-thread stack; raise the
# soft limit here (and fail with the reason when the OS refuses).
# shellcheck source=tools/stack_limit.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/stack_limit.sh"
if ! aclida_require_stack; then
   echo "run_e2e: cannot raise the stack limit (KI-037); see the message above" >&2
   exit 1
fi

# CI build switches: a program whose library objects come from a restored
# cache entry is reused exactly when its sources are unchanged
# (tools/ci/ci_build_switches.sh).
# shellcheck source=tools/ci/ci_build_switches.sh
# shellcheck disable=SC1091
source "$REPO_ROOT/tools/ci/ci_build_switches.sh"

all_backends=0
build=1
filters=()
for arg in "$@"; do
   case "$arg" in
      --all-backends) all_backends=1 ;;
      --no-build)     build=0 ;;
      -h|--help)      sed -n '2,39p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
      -*)             echo "run_e2e: unknown option $arg" >&2; exit 2 ;;
      *)              filters+=("$arg") ;;
   esac
done

# --- bbt ---------------------------------------------------------------------
BBT_BIN="${BBT:-}"
if [[ -z "$BBT_BIN" ]]; then
   if command -v bbt >/dev/null 2>&1; then
      BBT_BIN="$(command -v bbt)"
   elif [[ -x "$HOME/.alire/bin/bbt" ]]; then
      BBT_BIN="$HOME/.alire/bin/bbt"
   fi
fi
if [[ -z "$BBT_BIN" || ! -x "$BBT_BIN" ]]; then
   echo "run_e2e: bbt not found (set BBT, or run: alr install bbt=0.3.0)" >&2
   exit 2
fi

# --- scenario directories ----------------------------------------------------
# Each entry is "<exec dir>|<scenario dir>".
suites=()
for scen_dir in "$REPO_ROOT"/libs/*/examples/*/tests; do
   [[ -d "$scen_dir" ]] || continue
   compgen -G "$scen_dir/*.md" >/dev/null || continue
   suites+=("$(dirname "$scen_dir")|$scen_dir")
done
if compgen -G "$REPO_ROOT/libs/docgen/tests/e2e/*.md" >/dev/null; then
   suites+=("$REPO_ROOT/libs/docgen|$REPO_ROOT/libs/docgen/tests/e2e")
fi

selected=()
for suite in "${suites[@]}"; do
   if (( ${#filters[@]} == 0 )); then
      selected+=("$suite")
      continue
   fi
   for f in "${filters[@]}"; do
      if [[ "${suite#*|}" == *"$f"* ]]; then
         selected+=("$suite")
         break
      fi
   done
done
if (( ${#selected[@]} == 0 )); then
   echo "run_e2e: no scenario directory matches: ${filters[*]:-(none)}" >&2
   exit 2
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/aclida-e2e.XXXXXX")"
trap 'rm -rf "$TMP_DIR"' EXIT

# A crate that pins its backend in its manifest (STRING_TYPE.set / .append,
# e.g. paragraph_demo on wide_string) only builds on that backend.
pinned_backend () {
   sed -nE 's/^[[:space:]]*STRING_TYPE\.(set|append)[[:space:]]*=[[:space:]]*"([a-z_]+)".*/\2/p' "$1/alire.toml" | head -1
}

# Suites to build and run: all the selected ones, or (--all-backends) those
# not pinned to another backend than $1.
active=()
select_active () {
   local suite dir pin
   active=()
   for suite in "${selected[@]}"; do
      dir="${suite%%|*}"
      pin="$(pinned_backend "$dir")"
      if [[ -z "$1" || -z "$pin" || "$pin" == "$1" ]]; then
         active+=("$suite")
      else
         printf 'skip  %-17s %s (pinned to %s)\n' "$1" "${suite#*|}" "$pin" | sed "s|$REPO_ROOT/||"
      fi
   done
}

# --- build -------------------------------------------------------------------
# The libraries (obj/ and lib/), the example programs, aclida-doc and
# aclida_common keep one object tree per backend (obj/<STRING_TYPE>...), so
# no object is ever wiped. bin/ is shared (the scenarios call ./bin/<name>)
# and gprbuild does not relink an executable that is newer than the objects
# of the backend it switches back to: bin/.string_type records the backend
# the executables were linked with, and bin/ is dropped when it differs.
build_all () {
   local suite dir backend marker
   for suite in "${active[@]}"; do
      dir="${suite%%|*}"
      backend="$(pinned_backend "$dir")"
      backend="${backend:-${STRING_TYPE:-standard}}"
      marker="$dir/bin/.string_type"
      if [[ -d "$dir/bin" && "$(cat "$marker" 2>/dev/null)" != "$backend" ]]; then
         rm -rf "$dir/bin"
      fi
      if ! (cd "$dir" && alr -q build -- "${ACLIDA_CI_GPRBUILD_SWITCHES[@]}" >"$TMP_DIR/build.log" 2>&1); then
         echo "run_e2e: build failed in ${dir#"$REPO_ROOT"/}" >&2
         tail -20 "$TMP_DIR/build.log" >&2
         return 1
      fi
      echo "$backend" >"$marker"
   done
}

# --- run ---------------------------------------------------------------------
run_all () {
   local label="$1" suite dir scen_dir status=0 log
   for suite in "${active[@]}"; do
      dir="${suite%%|*}"
      scen_dir="${suite#*|}"
      log="$TMP_DIR/$(basename "$dir").log"
      # Colour variables unset: output goes to a file (not a terminal), so a
      # scenario sees colour only when it forces it (FORCE_COLOR=... cmd).
      # The CI markers go too: termicap maps a set CI variable to Basic_16, so
      # on a GitHub runner every scenario then emitted ANSI escapes and the
      # exact-match assertions failed on them (TERM=xterm-256color job).
      if (cd "$dir" && env -u FORCE_COLOR -u CLICOLOR_FORCE -u CLICOLOR -u NO_COLOR \
             -u CI -u GITHUB_ACTIONS -u CONTINUOUS_INTEGRATION \
             "$BBT_BIN" --yes --cleanup --keep_going --exact_match --ignore_blank_lines --exec_dir "$dir" --tmp_dir "$TMP_DIR" "$scen_dir"/*.md >"$log" 2>&1); then
         printf 'ok    %-17s %s\n' "$label" "${scen_dir#"$REPO_ROOT"/}"
      else
         printf 'FAIL  %-17s %s\n' "$label" "${scen_dir#"$REPO_ROOT"/}"
         grep -E -A8 'NOK|not found|Couldn.t run' "$log" | head -60 | sed 's/^/        /'
         status=1
      fi
   done
   return "$status"
}

overall=0
if (( all_backends )); then
   for backend in "${ALL_BACKENDS[@]}"; do
      export STRING_TYPE="$backend"
      echo "=== backend: $backend ==="
      select_active "$backend"
      if ! build_all; then overall=1; continue; fi
      run_all "$backend" || overall=1
   done
   # Leave the tree built on the default backend.
   unset STRING_TYPE
   echo "=== rebuilding with the default backends ==="
   select_active ""
   build_all || overall=1
else
   select_active ""
   if (( build )) && ! build_all; then
      exit 1
   fi
   run_all "${STRING_TYPE:-standard}" || overall=1
fi

exit "$overall"
