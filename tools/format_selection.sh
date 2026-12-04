#!/usr/bin/env bash
# format_selection.sh - the Ada sources the formatter judges, shared by tools/pre_review.sh (the
# FORMAT check) and tools/format_code.sh (gmake format), so that the two cannot drift.
#
# Sourced, not run. The caller runs from the repository root.
#
#   FORMAT_OPTIONS                  the gnatformat options (an array; must match `package Format`
#                                   in the .gpr files)
#   format_resolve_gnatformat       prints the gnatformat binary: $GNATFORMAT when set, else PATH,
#                                   else ~/.alire/bin/gnatformat; prints nothing when none is usable
#   format_selected_files BASE_SHA [committed|worktree]
#                                   prints the Ada sources (libs/**, *.ads and *.adb, existing on
#                                   disk) that BASE_SHA...HEAD adds or modifies. With "worktree" it
#                                   also prints the tracked changes against HEAD and the untracked
#                                   sources. One path per line, sorted, without duplicates.

# shellcheck disable=SC2034 # read by the scripts that source this file
FORMAT_OPTIONS=(--no-project -w 120 --charset utf-8)

format_resolve_gnatformat() {
   if [[ -n "${GNATFORMAT:-}" ]]; then
      command -v "$GNATFORMAT" 2>/dev/null || true
   elif command -v gnatformat >/dev/null 2>&1; then
      command -v gnatformat
   elif [[ -x "$HOME/.alire/bin/gnatformat" ]]; then
      printf '%s\n' "$HOME/.alire/bin/gnatformat"
   fi
}

format_selected_files() {
   local base_sha="$1" mode="${2:-committed}" name
   local -a specs=('libs/*.ads' 'libs/*.adb')
   {
      git diff --name-only --no-renames --diff-filter=AM "$base_sha...HEAD" -- "${specs[@]}"
      if [[ "$mode" == worktree ]]; then
         git diff --name-only --no-renames --diff-filter=AM HEAD -- "${specs[@]}"
         git ls-files --others --exclude-standard -- "${specs[@]}"
      fi
   } | sort -u | while IFS= read -r name; do
      if [[ -n "$name" && -f "$name" ]]; then
         printf '%s\n' "$name"
      fi
   done
}
