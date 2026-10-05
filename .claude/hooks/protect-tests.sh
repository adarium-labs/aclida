#!/bin/bash
# Hook: Block test file modifications during implementation phase.
# Tests are derived from requirements and specs, not from implementation.
#
# This hook is CONDITIONAL: it only blocks when the implementation lock
# file exists (.claude/.impl-lock). The orchestrator creates this file
# before Phase 5 (implementation) and removes it afterward.
# During Phase 4 (spec-to-test), the lock does not exist, so test
# writing is allowed.

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

# Nothing to check if no file path
[ -z "$FILE_PATH" ] && exit 0

# Only block if editing test source files
if echo "$FILE_PATH" | grep -qE 'tests/src/.*\.(ads|adb)$'; then
   # Check if we're in implementation mode
   LOCK_FILE="${CLAUDE_PROJECT_DIR:-.}/.claude/.impl-lock"
   if [ -f "$LOCK_FILE" ]; then
      echo "BLOCKED: Test files in tests/src/ cannot be modified during implementation." >&2
      echo "Tests are derived from requirements and specs — not from implementation." >&2
      echo "If you believe a test is incorrect, STOP and consult the user." >&2
      exit 2
   fi
fi

exit 0
