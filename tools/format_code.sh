#!/bin/bash

# format_code.sh
# Format every Ada source under libs/<lib>/{src,tests/src,examples/*/src}.
#
# Uses --no-project mode to avoid issues with External_As_List in
# Alire-generated config files (unsupported by gnatformat).
#
# Add new libraries by simply creating libs/<new_lib>/src/; this script will
# pick them up automatically. The toolchain is reached through `alr exec` from
# libs/cli (any Alire crate with a usable toolchain would do).

set -e

# Repository root (absolute) and toolchain entry point.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TOOLCHAIN_DIR="$REPO_ROOT/libs/cli"

# Format settings (must match `package Format` in the .gpr files).
FORMAT_OPTS="--no-project -w 120 --charset utf-8"

cd "$TOOLCHAIN_DIR"

echo "=== Code Formatter ==="

format_sources () {
    local label="$1"; shift
    local sources=("$@")
    [ ${#sources[@]} -eq 0 ] && return 0
    echo "Formatting $label..."
    alr exec -- gnatformat $FORMAT_OPTS "${sources[@]}"
}

# Discover every libs/<lib>/ directory at depth 1.
shopt -s nullglob
for lib_dir in "$REPO_ROOT"/libs/*/; do
    lib_name="$(basename "$lib_dir")"

    # Library sources.
    mapfile -t lib_srcs < <(find "$lib_dir/src" -maxdepth 1 -type f \( -name '*.ads' -o -name '*.adb' \) 2>/dev/null | sort)
    format_sources "libs/$lib_name/src" "${lib_srcs[@]}"

    # Test sources.
    if [ -d "$lib_dir/tests/src" ]; then
        mapfile -t test_srcs < <(find "$lib_dir/tests/src" -maxdepth 1 -type f \( -name '*.ads' -o -name '*.adb' \) 2>/dev/null | sort)
        format_sources "libs/$lib_name/tests/src" "${test_srcs[@]}"
    fi

    # Examples (multiple sub-examples with src/ dirs). Skip Alire pin caches.
    if [ -d "$lib_dir/examples" ]; then
        mapfile -t example_srcs < <(find "$lib_dir/examples" \
            -path '*/alire/cache/*' -prune -o \
            -type f \( -path '*/src/*.ads' -o -path '*/src/*.adb' \) -print 2>/dev/null | sort)
        format_sources "libs/$lib_name/examples" "${example_srcs[@]}"
    fi
done

echo "=== Code formatting complete ==="
