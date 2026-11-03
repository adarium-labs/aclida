#!/bin/bash

# format_code.sh
# Format every Ada source under
# libs/<lib>/{src,tests/src,tests/support,examples/*/src}.
#
# Uses --no-project mode to avoid issues with External_As_List in
# Alire-generated config files (unsupported by gnatformat).
#
# Add new libraries by simply creating libs/<new_lib>/src/; this script will
# pick them up automatically. The toolchain is reached through `alr exec` from
# libs/cli (any Alire crate with a usable toolchain would do); set
# ACLIDA_FORMAT_TOOLCHAIN to point at that crate when formatting an out-of-tree
# tree whose copy has no libs/cli directory.

set -e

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

# Format settings (must match `package Format` in the .gpr files).
FORMAT_OPTS="--no-project -w 120 --charset utf-8"

# gnatformat: $GNATFORMAT override, else PATH, else ~/.alire/bin (`alr install
# gnatformat`). Resolved before the `cd` below so a relative override still works.
GNATFORMAT_BIN="${GNATFORMAT:-}"
if [[ -z "$GNATFORMAT_BIN" ]]; then
    if command -v gnatformat >/dev/null 2>&1; then
        GNATFORMAT_BIN="$(command -v gnatformat)"
    elif [[ -x "$HOME/.alire/bin/gnatformat" ]]; then
        GNATFORMAT_BIN="$HOME/.alire/bin/gnatformat"
    fi
fi
if [[ -z "$GNATFORMAT_BIN" || ! -x "$GNATFORMAT_BIN" ]]; then
    echo "format_code.sh: gnatformat not found (set GNATFORMAT, or run: alr install gnatformat)" >&2
    exit 2
fi

cd "$TOOLCHAIN_DIR"

echo "=== Code Formatter ==="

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
    alr exec -- "$GNATFORMAT_BIN" $FORMAT_OPTS "${sources[@]}"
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
