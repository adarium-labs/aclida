#!/bin/bash
# Hook: Block direct gprbuild/gnatprove/gnatformat calls.
# These must go through Alire: alr build, alr exec -- gprbuild, etc.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Nothing to check if no command
[ -z "$COMMAND" ] && exit 0

# Block direct gprbuild (but allow "alr exec -- gprbuild" and "alr build")
if echo "$COMMAND" | grep -qE '(^|\s|&&|\|)gprbuild(\s|$)' && \
   ! echo "$COMMAND" | grep -q 'alr exec'; then
  echo "BLOCKED: Do not call gprbuild directly. Use 'alr build' or 'alr exec -- gprbuild ...'" >&2
  exit 2
fi

# Block direct gnatprove (must use alr exec --)
if echo "$COMMAND" | grep -qE '(^|\s|&&|\|)gnatprove(\s|$)' && \
   ! echo "$COMMAND" | grep -q 'alr exec'; then
  echo "BLOCKED: Do not call gnatprove directly. Use 'alr exec -- gnatprove ...'" >&2
  exit 2
fi

# Block direct gnatformat (must use alr exec -- or ./tools/format_code.sh)
if echo "$COMMAND" | grep -qE '(^|\s|&&|\|)gnatformat(\s|$)' && \
   ! echo "$COMMAND" | grep -q 'alr exec' && \
   ! echo "$COMMAND" | grep -q 'format_code.sh'; then
  echo "BLOCKED: Do not call gnatformat directly. Use 'alr exec -- gnatformat ...' or './tools/format_code.sh'" >&2
  exit 2
fi

exit 0
