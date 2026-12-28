#!/usr/bin/env bash
# Checks the crate configuration copy of the validation_truncation suite (A-U5b-53-15). The copy must be the
# configuration generated for aclida_cli (libs/cli/config/aclida_cli_config.ads) with exactly one substitution:
# Max_Collected_Errors 32 -> 1. Run after the build of libs/cli/tests, which generates the configuration.
# Read-only; exits 1 on any other difference, or when a file is missing.
# Host-dependent constants are ignored in the generated configuration only, and only these three (the copy must not
# carry them: a copy line for them is a difference). They are not read by any compiled source (grep, 2026-12-28):
#   Alire_Host_OS, Alire_Host_Arch, Alire_Host_Distro
set -eu -o pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
GENERATED=$ROOT/libs/cli/config/aclida_cli_config.ads
COPY=$ROOT/libs/cli/tests/validation_truncation/seam/src/aclida_cli_config.ads
HOST_CONSTANT='^Alire_Host_(OS|Arch|Distro) : '

# Declarations only: comments and blank lines dropped, runs of blanks collapsed, so the alignment of the two files
# does not count as a difference.
normalize() {
  grep -v -E '^[[:space:]]*(--|$)' "$1" \
    | sed -E 's/[[:space:]]+/ /g; s/ +:= +/ := /g; s/ +: +/ : /g; s/^ //; s/ +$//'
}

for file in "$GENERATED" "$COPY"; do
  test -f "$file" || { echo "check-truncation-config: missing $file (build libs/cli/tests first)" >&2; exit 1; }
done

generated_view() {
  normalize "$GENERATED" | grep -v -E "$HOST_CONSTANT" || true
}

differences=$(diff <(generated_view) <(normalize "$COPY") | grep -E '^[<>]' || true)
expected='< Max_Collected_Errors : constant := 32;
> Max_Collected_Errors : constant := 1;'

if [ "$differences" != "$expected" ]; then
  echo "check-truncation-config: the copy is not the generated configuration with Max_Collected_Errors = 1 only" >&2
  echo "differences (generated < copy >):" >&2
  printf '%s\n' "$differences" >&2
  exit 1
fi
echo "check-truncation-config: ok (copy = generated, only Max_Collected_Errors 32 -> 1)"
