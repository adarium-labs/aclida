#!/usr/bin/env bash
# Compile-time probe of the shipped help surface (Track 2 / A23, ADR-0036).
#
# * The positive probe `with`s only the shipped aclida_cli library, builds a
#   help document through the public Builder/Renderer handle API, installs a
#   v2 Renderer_Func that pulls its section through the public help facade,
#   renders and frees it, and prints the byte size of the public help types
#   so llr_12_help.27 can be checked.
# * Eight negative probes must FAIL to compile: the private IR records
#   (Section_Vector, Help_Section, Group_List, Definition_List), the private
#   Example_Vector collection (A8), the private child Help.List_Layout, the
#   test-project-only Help.Test_Seam, and a half-migrated v1 renderer
#   profile.
#
# Usage:
#   tests/scripts/check_help_surface.sh
#
# Exit codes:
#   0  the positive probe rendered and every negative probe was rejected
#   1  the positive probe failed, a size exceeded 8 KiB, or a negative probe
#      compiled / failed wrongly
set -euo pipefail

# llr_12_help.27: no public help extension type exceeds 8 KiB.
MAX_PUBLIC_HELP_TYPE_BYTES=8192

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TESTS_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CLI_DIR="$(cd "$TESTS_DIR/.." && pwd)"
PROBE_DIR="$TESTS_DIR/probe_help_surface"

# Guard the maximum-configuration constants the positive probe measures
# against: if libs/cli/alire.toml moves the bounds, the probe's 32/64
# objects no longer describe the maximum and this script must be updated.
if ! grep -q 'Max_Annotations_Per_Entry = {.*last = 32' "$CLI_DIR/alire.toml"; then
   printf 'FAIL: help config bounds changed, update the probe maximum-configuration constants (Max_Annotations_Per_Entry)\n' >&2
   exit 1
fi
if ! grep -q 'Max_Examples = {.*last = 64' "$CLI_DIR/alire.toml"; then
   printf 'FAIL: help config bounds changed, update the probe maximum-configuration constants (Max_Examples)\n' >&2
   exit 1
fi

overall=0

run_negative () {
   local name="$1" source="$2" marker="$3" log
   log="$(mktemp)"
   if (cd "$CLI_DIR" && alr exec -- gprbuild -P "$PROBE_DIR/help_surface_negative.gpr" \
         -XNEGATIVE_MAIN="$source" -p) >"$log" 2>&1; then
      printf 'FAIL: negative probe %s compiled unexpectedly\n' "$name"
      cat "$log"
      overall=1
   elif ! grep -q "$marker" "$log"; then
      printf 'FAIL: negative probe %s failed for an unexpected reason (wanted: %s)\n' "$name" "$marker"
      cat "$log"
      overall=1
   else
      printf 'ok: %s\n' "$name"
   fi
   rm -f "$log"
}

if ! (cd "$CLI_DIR" && alr exec -- gprbuild -P "$PROBE_DIR/help_surface_probe.gpr" -p) 2>&1 | tail -4; then
   printf 'FAIL: positive probe did not build\n'
   exit 1
fi

plog="$(mktemp)"
if ! "$PROBE_DIR/bin/help_surface_probe" >"$plog" 2>&1; then
   printf 'FAIL: positive probe did not render within the size bound\n'
   cat "$plog"
   rm -f "$plog"
   exit 1
fi
cat "$plog"
# Defence in depth: the probe already exits non-zero on a violation.
if ! awk -v max="$MAX_PUBLIC_HELP_TYPE_BYTES" '
     /^[A-Za-z_]+= / {
        name = $1; sub(/=.*/, "", name);
        val = $2 + 0;
        if (name != "rendered_bytes" && val > max) {
           printf "FAIL: %s size %d exceeds %d\n", name, val, max;
           bad = 1;
        }
     }
     END { exit bad }
   ' "$plog"; then
   overall=1
fi
rm -f "$plog"

run_negative "Section_Vector is not visible to an application" \
   help_surface_negative_section.adb '"Section_Vector" is not a visible entity'
run_negative "Help.Test_Seam is not shipped in the library" \
   help_surface_negative_seam.adb 'file "aclida-cli-help-test_seam.ads" not found'
run_negative "Help_Section is not visible to an application" \
   help_surface_negative_help_section.adb '"Help_Section" is not a visible entity'
run_negative "Group_List is not visible to an application" \
   help_surface_negative_group_list.adb '"Group_List" is not a visible entity'
run_negative "Definition_List is not visible to an application" \
   help_surface_negative_definition_list.adb '"Definition_List" is not a visible entity'
run_negative "Example_Vector is not visible to an application" \
   help_surface_negative_example_vector.adb '"Example_Vector" is not a visible entity'
run_negative "Help.List_Layout is a private child" \
   help_surface_negative_list_layout.adb 'private child unit'
run_negative "a v1 renderer profile is rejected" \
   help_surface_negative_v1_renderer.adb 'expected type "Renderer_Func"'

exit "$overall"
