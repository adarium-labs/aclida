#!/usr/bin/env bash
# check_workflow.sh — mechanical oracle of the feature-workflow surface.
#
# The workflow is defined once, in engine/workflow/tasks/<task>.md, and every
# harness reaches it through a thin wrapper: .claude/agents/<task>.md (Claude
# Code), .codex/agents/<task>.toml (Codex), .opencode/agents/<task>.md
# (OpenCode), plus a /<task> command in both command directories. /dev drives
# the chain through workflow/<feature>/plan.md and questions.md. This script
# fails when any of that drifts: a task without a spec section, a wrapper
# that does not point at its spec, /dev bodies that differ between harnesses,
# or an oracle citing a gmake target that does not exist.
set -euo pipefail
cd "$(dirname "$0")/.."

status=0
fail() { echo "FAIL: $*" >&2; status=1; }

TASKS=(hlr llr architecture plan ads test-generation example implementation prove validate review)
SECTIONS=("## Purpose" "## Inputs" "## Outputs" "## Procedure" "## Oracle" "## Escalation" "## Paseo dispatch")

for t in "${TASKS[@]}"; do
  spec="engine/workflow/tasks/$t.md"
  if [ ! -f "$spec" ]; then fail "$spec missing"; continue; fi
  for s in "${SECTIONS[@]}"; do
    grep -qF "$s" "$spec" || fail "$spec lacks the section '$s'"
  done
  for w in ".claude/agents/$t.md" ".codex/agents/$t.toml" ".opencode/agents/$t.md"; do
    if [ ! -f "$w" ]; then fail "$w missing"; continue; fi
    grep -qF "engine/workflow/tasks/$t.md" "$w" || fail "$w does not point at $spec"
  done
  for c in ".opencode/commands/$t.md" ".claude/commands/$t.md"; do
    [ -f "$c" ] || fail "$c missing"
  done
done

[ -f engine/workflow/tasks/coverage.md ] && fail "engine/workflow/tasks/coverage.md must be removed (no gnatcov in the toolchain)"
for old in spec-write tech-spec spec-to-ads spec-to-test example-update ada-implement; do
  [ -f ".opencode/agents/$old.md" ] && fail ".opencode/agents/$old.md is a retired phase agent"
done

# The two /dev commands carry the same body under harness-specific frontmatter.
body() { awk 'BEGIN{fm=0} NR==1 && $0=="---"{fm=1; next} fm==1 && $0=="---"{fm=2; next} fm!=1{print}' "$1"; }
for c in .opencode/commands/dev.md .claude/commands/dev.md; do [ -f "$c" ] || fail "$c missing"; done
if [ -f .opencode/commands/dev.md ] && [ -f .claude/commands/dev.md ]; then
  diff -q <(body .opencode/commands/dev.md) <(body .claude/commands/dev.md) >/dev/null \
    || fail "/dev bodies differ between .opencode/commands and .claude/commands"
  grep -q 'roadmap.ts next' .opencode/commands/dev.md || fail "/dev lost the roadmap no-argument mode"
  grep -q 'workflow/<feature>/plan.md' .opencode/commands/dev.md || fail "/dev does not drive workflow/<feature>/plan.md"
  grep -q 'questions.md' .opencode/commands/dev.md || fail "/dev does not relay questions.md"
fi

# Every gmake target an oracle cites must exist.
targets=$(gmake -s help | awk '/^  [a-zA-Z]/{print $1}')
cited=$(grep -ohE 'gmake [a-z][a-z0-9-]*' engine/workflow/tasks/*.md .opencode/commands/dev.md 2>/dev/null | awk '{print $2}' | sort -u)
for c in $cited; do
  grep -qx "$c" <<<"$targets" || fail "an oracle cites the unknown target 'gmake $c'"
done

grep -qi 'extend' engine/workflow/tasks/hlr.md 2>/dev/null || fail "hlr spec lacks the CONOPS-coverage rule (extend the CONOPS first)"
grep -qi 'signoff' AGENTS.md || fail "AGENTS.md lacks the human-only signoff rule"
grep -q 'engine/workflow' AGENTS.md || fail "AGENTS.md lacks the feature workflow section"
[ -f workflow/README.md ] || fail "workflow/README.md missing"

if [ $status -eq 0 ]; then
  echo "check_workflow: ${#TASKS[@]} tasks, thin agents for 3 harnesses, /dev twins in step, every cited gmake target resolves"
fi
exit $status
