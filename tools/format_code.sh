#!/bin/bash

# format_code.sh [--base <ref>] [--all]
#
# Reformats the Ada sources (gnatformat). Two selections:
#
#   default   the Ada sources that tools/pre_review.sh FORMAT judges, so that a format run fixes
#             what the gate reports: the sources added or modified by BASE...HEAD, plus the
#             working-tree changes (tracked and untracked). BASE defaults to the merge-base with
#             main, as pre-review does. Nothing else is touched. Options and selection come from
#             tools/format_selection.sh, shared with pre-review.
#   --all     every Ada source under libs/<lib>/{src,tests/src,tests/support,examples/*/src}
#             (also FORMAT_ALL=1; `gmake format-all`).
#
# Uses --no-project mode to avoid issues with External_As_List in
# Alire-generated config files (unsupported by gnatformat).
#
# Add new libraries by simply creating libs/<new_lib>/src/; the --all selection
# picks them up automatically. The --all toolchain is reached through `alr exec` from
# libs/cli (any Alire crate with a usable toolchain would do); set
# ACLIDA_FORMAT_TOOLCHAIN to point at that crate when formatting an out-of-tree
# tree whose copy has no libs/cli directory.
#
# Environment: GNATFORMAT (gnatformat binary), FORMAT_ALL (1 = --all).
# Exit: 0 done (or nothing to format); 2 usage, repository or gnatformat error.

set -e

usage() { echo "usage: tools/format_code.sh [--base <ref>] [--all]" >&2; }

BASE=""
FORMAT_ALL_TREE="${FORMAT_ALL:-0}"
while (( $# > 0 )); do
    case "$1" in
        --base)
            if [[ $# -lt 2 || -z "$2" ]]; then
                echo "format_code.sh: --base needs a ref (gmake format BASE=<ref>)" >&2
                exit 2
            fi
            BASE="$2"
            shift 2
            ;;
        --all) FORMAT_ALL_TREE=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "format_code.sh: unknown argument '$1'" >&2; usage; exit 2 ;;
    esac
done

# Temporary files created for status-preserving source enumeration. A trap
# removes whatever is still pending on EXIT, INT or TERM, so an interrupted or
# failed run cannot leave them behind. `TEMP_FILES` is non-empty only while a
# collect_sources_into call is in flight.
TEMP_FILES=()
cleanup_temp_files () {
    if (( ${#TEMP_FILES[@]} > 0 )); then
        local __i
        for __i in "${TEMP_FILES[@]}"; do
            rm -f "${__i}"
        done
    fi
    TEMP_FILES=()
}
trap 'cleanup_temp_files' EXIT
trap 'cleanup_temp_files; exit 130' INT TERM

# Repository root (absolute) and toolchain entry point.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLCHAIN_DIR="${ACLIDA_FORMAT_TOOLCHAIN:-$REPO_ROOT/libs/cli}"

# Format settings (FORMAT_OPTIONS, must match `package Format` in the .gpr files) and the
# selection of the default mode: the same code as the pre-review FORMAT check.
# shellcheck source=format_selection.sh
source "$REPO_ROOT/tools/format_selection.sh"

# gnatformat: $GNATFORMAT override, else PATH, else ~/.alire/bin (`alr install
# gnatformat`). Resolved before the `cd` below so a relative override still works.
GNATFORMAT_BIN="$(format_resolve_gnatformat)"
if [[ -z "$GNATFORMAT_BIN" || ! -x "$GNATFORMAT_BIN" ]]; then
    echo "format_code.sh: gnatformat not found (set GNATFORMAT, or run: alr install gnatformat)" >&2
    exit 2
fi
case "$GNATFORMAT_BIN" in
    /*) ;;
    */*) GNATFORMAT_BIN="$PWD/$GNATFORMAT_BIN" ;;
esac

if (( FORMAT_ALL_TREE == 0 )); then
    # The changed sources, as pre-review selects them, from the repository root.
    cd "$REPO_ROOT"
    if [[ -z "$BASE" ]]; then
        BASE="$(git merge-base HEAD main 2>/dev/null)" || BASE=""
        if [[ -z "$BASE" ]]; then
            echo "format_code.sh: no merge-base with main; pass --base <ref> or --all" >&2
            exit 2
        fi
    fi
    if ! BASE_SHA="$(git rev-parse --verify --quiet "$BASE^{commit}")"; then
        echo "format_code.sh: '$BASE' is not a commit" >&2
        exit 2
    fi
    changed=()
    while IFS= read -r name; do
        if [[ -n "$name" ]]; then
            changed+=("$name")
        fi
    done < <(format_selected_files "$BASE_SHA" worktree)
    echo "=== Code Formatter (changed Ada sources: $BASE...HEAD and the working tree) ==="
    if (( ${#changed[@]} == 0 )); then
        echo "No changed Ada source: nothing to format."
        exit 0
    fi
    echo "Formatting ${#changed[@]} changed Ada file(s)..."
    "$GNATFORMAT_BIN" "${FORMAT_OPTIONS[@]}" "${changed[@]}"
    echo "=== Code formatting complete ==="
    exit 0
fi

cd "$TOOLCHAIN_DIR"

echo "=== Code Formatter (every Ada source) ==="

# Populate the array named by $1 with one element per `find` result. Reading
# line by line keeps each discovered path a single argument even when the
# checkout lives under a directory whose name contains spaces. `find` and
# `sort` statuses are captured explicitly so a partial or empty enumeration
# cannot be mistaken for a clean run (a process substitution would swallow
# the producer's status and hide its diagnostics).
collect_sources_into () {
    local __name="$1"; shift
    eval "$__name=()"
    local __raw __err __fstatus=0 __sstatus=0 __line
    __raw="$(mktemp)"; TEMP_FILES+=("${__raw}")
    __err="$(mktemp)"; TEMP_FILES+=("${__err}")
    find "$@" >"${__raw}" 2>"${__err}" || __fstatus=$?
    if (( __fstatus != 0 )); then
        echo "format_code.sh: source enumeration failed (find exit ${__fstatus}):" >&2
        sed 's/^/    /' "${__err}" >&2
        cleanup_temp_files
        return 1
    fi
    sort "${__raw}" -o "${__raw}" || __sstatus=$?
    if (( __sstatus != 0 )); then
        echo "format_code.sh: source enumeration failed (sort exit ${__sstatus})." >&2
        cleanup_temp_files
        return 1
    fi
    while IFS= read -r __line; do
        eval "$__name+=($(printf '%q' "$__line"))"
    done <"${__raw}"
    cleanup_temp_files
    return 0
}

format_sources () {
    local label="$1"; shift
    local sources=("$@")
    [ ${#sources[@]} -eq 0 ] && return 0
    echo "Formatting $label..."
    alr exec -- "$GNATFORMAT_BIN" "${FORMAT_OPTIONS[@]}" "${sources[@]}"
}

# Discover every libs/<lib>/ directory at depth 1.
shopt -s nullglob
for lib_dir in "$REPO_ROOT"/libs/*/; do
    lib_name="$(basename "$lib_dir")"

    # Library sources. Every library is expected to have src/ with sources.
    lib_srcs=()
    collect_sources_into lib_srcs "$lib_dir/src" \
        -maxdepth 1 -type f \( -name '*.ads' -o -name '*.adb' \) || exit 1
    if [ ${#lib_srcs[@]} -eq 0 ]; then
        echo "format_code.sh: no Ada sources under libs/$lib_name/src; aborting." >&2
        exit 1
    fi
    format_sources "libs/$lib_name/src" "${lib_srcs[@]}"

    # Test sources (only when the directory exists). tests/support/ holds the
    # shared test seams, on several test projects' Source_Dirs.
    for test_dir_name in src support; do
        test_dir="$lib_dir/tests/$test_dir_name"
        [ -d "$test_dir" ] || continue
        test_srcs=()
        collect_sources_into test_srcs "$test_dir" \
            -maxdepth 1 -type f \( -name '*.ads' -o -name '*.adb' \) || exit 1
        if [ ${#test_srcs[@]} -eq 0 ]; then
            [ "$test_dir_name" = "src" ] || continue
            echo "format_code.sh: no Ada sources under libs/$lib_name/tests/src; aborting." >&2
            exit 1
        fi
        format_sources "libs/$lib_name/tests/$test_dir_name" "${test_srcs[@]}"
    done

    # Examples (multiple sub-examples with src/ dirs). Skip Alire pin caches.
    # An examples/ directory may be a placeholder with no sources yet
    # (libs/layout), so an empty result is allowed here; enumeration errors
    # are still fatal.
    if [ -d "$lib_dir/examples" ]; then
        example_srcs=()
        collect_sources_into example_srcs "$lib_dir/examples" \
            -path '*/alire/cache/*' -prune -o \
            -type f \( -path '*/src/*.ads' -o -path '*/src/*.adb' \) -print || exit 1
        format_sources "libs/$lib_name/examples" "${example_srcs[@]}"
    fi
done

echo "=== Code formatting complete ==="
