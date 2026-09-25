#!/usr/bin/env bash
# =============================================================================
#  markdown_lint.sh - Structural Markdown lint gate over the aclida-doc goldens
#
#  Part of the aclida_docgen tool crate (MARKDOWN-DOC-GEN).
#  Req coverage: REQ-MKDN-003 (structural Markdown lint gate) in service of
#  FUNC-MKDN-002 (GFM/CommonMark-conformant, static-site-consumable output).
#
#  Scope: STRUCTURAL validity only (headings, fences, tables, links) - the
#  linter's error-level verdict.  Stylistic preferences (line length, bare
#  URLs, ...) are out of scope and tolerated visibly, mirroring REQ-MAN-005's
#  mandoc STYLE handling.
#
#  Usage:
#      scripts/markdown_lint.sh                    # gate over test-data/goldens
#      ACLIDA_DOCGEN_STRICT=1 scripts/markdown_lint.sh
#                                                  # CI mode: a missing linter
#                                                  # is a HARD failure
#
#  Behaviour (REQ-MKDN-003), linter probe order:
#    * markdownlint-cli2, then markdownlint, then mdl - first found wins.
#    * if NONE is installed:
#        - prints a VISIBLE skip diagnostic (never a silent pass), exit 0,
#        - with ACLIDA_DOCGEN_STRICT=1 the skip is a hard failure (exit 1).
#    * a non-zero verdict (rule violation) fails the whole run after listing
#      the pages.
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRATE_DIR="$(cd "${HERE}/.." && pwd)"
GOLDENS_DIR="${CRATE_DIR}/test-data/goldens/markdown"

if [[ ! -d "${GOLDENS_DIR}" ]]; then
  echo "markdown_lint: no Markdown golden directory at ${GOLDENS_DIR} yet."
  echo "SKIP: no Markdown goldens generated (run scripts/regen_fixtures.sh first)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "markdown_lint: ACLIDA_DOCGEN_STRICT=1 -> treating missing goldens as failure." >&2
    exit 1
  fi
  exit 0
fi

Pages="$(find "${GOLDENS_DIR}" -type f -name '*.md' | sort)"
if [[ -z "${Pages}" ]]; then
  echo "markdown_lint: no .md golden pages found under ${GOLDENS_DIR}"
  echo "SKIP: nothing to lint (run scripts/regen_fixtures.sh first)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "markdown_lint: ACLIDA_DOCGEN_STRICT=1 -> SKIP is a hard failure." >&2
    exit 1
  fi
  exit 0
fi

#  Curated structural configuration: keep the structural rule families and
#  disable documented stylistic ones.  markdownlint rule ids are stable; the
#  config is written to a temp file so the gate stays dependency-free.
Config_File="$(mktemp "${TMPDIR:-/tmp}/aclida-md-lint.XXXXXX")"
trap 'rm -f "${Config_File}"' EXIT
cat > "${Config_File}" <<'JSON'
{
  "default": true,
  "MD013": false,
  "MD033": false,
  "MD034": false,
  "MD036": false,
  "MD041": false
}
JSON

Linter=""
if command -v markdownlint-cli2 > /dev/null 2>&1; then
  Linter="markdownlint-cli2"
elif command -v markdownlint > /dev/null 2>&1; then
  Linter="markdownlint"
elif command -v mdl > /dev/null 2>&1; then
  Linter="mdl"
fi

if [[ -z "${Linter}" ]]; then
  echo "SKIP: no markdownlint found (structural lint gate skipped)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "markdown_lint: ACLIDA_DOCGEN_STRICT=1 -> SKIP is a hard failure." >&2
    exit 1
  fi
  exit 0
fi

echo "markdown_lint: structural gate over ${GOLDENS_DIR} with ${Linter}"

Gate_Tmp="$(mktemp "${TMPDIR:-/tmp}/aclida-md-lint-out.XXXXXX")"
trap 'rm -f "${Config_File}" "${Gate_Tmp}"' EXIT

Failed=0
Failed_Pages=""
Checked=0
while IFS= read -r Page; do
  Checked=$((Checked + 1))
  case "${Linter}" in
    markdownlint-cli2)
      markdownlint-cli2 --config "${Config_File}" "${Page}" > "${Gate_Tmp}" 2>&1
      ;;
    markdownlint)
      markdownlint --config "${Config_File}" "${Page}" > "${Gate_Tmp}" 2>&1
      ;;
    mdl)
      #  mdl has no config-file flag in all versions; run with defaults and
      #  tolerate its stylistic output by looking at the exit status only.
      mdl "${Page}" > "${Gate_Tmp}" 2>&1
      ;;
  esac
  Gate_Es=$?
  if [[ ${Gate_Es} -ne 0 ]]; then
    echo "FAIL: ${Linter} rejected ${Page}" >&2
    sed 's/^/      /' "${Gate_Tmp}" >&2
    Failed=$((Failed + 1))
    Failed_Pages="${Failed_Pages}\n  ${Page}"
  fi
done <<< "${Pages}"

echo "markdown_lint: ${Checked} page(s) checked, ${Failed} structural failure(s)."

if [[ ${Failed} -gt 0 ]]; then
  echo -e "markdown_lint: FAILING PAGES:${Failed_Pages}" >&2
  exit 1
fi
exit 0
