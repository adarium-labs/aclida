#!/usr/bin/env bash
# =============================================================================
#  groff_gate.sh - Parse-validity gate over the aclida-doc golden pages
#
#  Part of the aclida_docgen tool crate (MAN-PAGE-GEN).
#  Req coverage: REQ-MAN-005 (groff/man parse gate) in service of
#  FUNC-MAN-002 (man(7)-conformant ROFF consumable by groff/man).
#
#  Scope: parse validity ONLY - the formatter's structural verdict.
#  Source-cosmetic findings (mandoc STYLE: e.g. long input lines) are
#  reported VISIBLE but tolerated, per REQ-MAN-005 "typographic appearance
#  is out of scope (tech spec section 10.4)".
#
#  Usage:
#      scripts/groff_gate.sh                    # gate over test-data/goldens
#      ACLIDA_DOCGEN_STRICT=1 scripts/groff_gate.sh
#                                               # CI mode: a missing formatter
#                                               # is a HARD failure
#
#  Behaviour (REQ-MAN-005), formatter probe order:
#    * if groff exists:  groff -man -Tutf8 -ww <page> > /dev/null
#    * elif mandoc exists:
#        mandoc -T lint <page>.  Probed BEFORE `man` because macOS ships BSD
#        man(1) whose option set has no -l (parse a local file).  With this
#        build the exit status discriminates classes: 0 = clean, 1 =
#        STYLE-only findings (tolerated here, printed visibly), 2+ = real
#        parse errors (the gate fails).
#    * elif man exists AND man supports -l (capability-checked):
#        man -l <page> > /dev/null
#    * if NEITHER formatter is usable:
#        - prints a VISIBLE skip diagnostic (never a silent pass), exit 0,
#        - with ACLIDA_DOCGEN_STRICT=1 the skip is a hard failure (exit 1).
#    * any real (non-style) formatter failure fails the whole run after
#      listing the pages.
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRATE_DIR="$(cd "${HERE}/.." && pwd)"
GOLDENS_DIR="${CRATE_DIR}/test-data/goldens/man"

if [[ ! -d "${GOLDENS_DIR}" ]]; then
  echo "groff_gate: no golden directory at ${GOLDENS_DIR} yet."
  echo "SKIP: no goldens generated (run scripts/regen_fixtures.sh first)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "groff_gate: ACLIDA_DOCGEN_STRICT=1 -> treating missing goldens as failure." >&2
    exit 1
  fi
  exit 0
fi

Formatter=""
Formatter_Args=()
if command -v groff > /dev/null 2>&1; then
  Formatter="groff"
  Formatter_Args=(-man -Tutf8 -ww)
elif command -v mandoc > /dev/null 2>&1; then
  Formatter="mandoc"
  Formatter_Args=(-T lint)
elif command -v man > /dev/null 2>&1; then
  if man -l 2>&1 | head -2 | grep -q "illegal option"; then
    #  man(1) rejects -l (no local-file mode): treat as absent.
    :
  else
    Formatter="man"
    Formatter_Args=(-l)
  fi
fi

if [[ -z "${Formatter}" ]]; then
  #  Req-MAN-005: the absence of the tools must be OBSERVABLE, not silent.
  echo "SKIP: no groff/man/mandoc formatter found (parse-validity gate skipped)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "groff_gate: ACLIDA_DOCGEN_STRICT=1 -> SKIP is a hard failure." >&2
    exit 1
  fi
  exit 0
fi

echo "groff_gate: parse gate over goldens with ${Formatter} ${Formatter_Args[*]}"

Pages="$(find "${GOLDENS_DIR}" -type f -name '*.[0-9]' | sort)"
if [[ -z "${Pages}" ]]; then
  echo "groff_gate: no .N golden pages found under ${GOLDENS_DIR}"
  echo "SKIP: nothing to parse (run scripts/regen_fixtures.sh first)."
  if [[ "${ACLIDA_DOCGEN_STRICT:-0}" == "1" ]]; then
    echo "groff_gate: ACLIDA_DOCGEN_STRICT=1 -> SKIP is a hard failure." >&2
    exit 1
  fi
  exit 0
fi

Gate_Tmp="/tmp/aclida-doc-groff-gate.$$"
trap 'rm -f "${Gate_Tmp}"' EXIT

Failed=0
Failed_Pages=""
Stylised=0
Checked=0
while IFS= read -r Page; do
  Checked=$((Checked + 1))
  "${Formatter}" "${Formatter_Args[@]}" "${Page}" > /dev/null 2> "${Gate_Tmp}"
  Gate_Es=$?
  if [[ ${Gate_Es} -ne 0 ]]; then
    if [[ "${Formatter}" == "mandoc" && ${Gate_Es} -eq 1 ]]; then
      #  mandoc exit 1 = STYLE-only findings (this build): visible, tolerated.
      Stylised=$((Stylised + 1))
      echo "STYLE (tolerated): ${Page}" >&2
      sed 's/^/      /' "${Gate_Tmp}" >&2
    else
      echo "FAIL: ${Formatter} rejected ${Page}" >&2
      sed 's/^/      /' "${Gate_Tmp}" >&2
      Failed=$((Failed + 1))
      Failed_Pages="${Failed_Pages}\n  ${Page}"
    fi
  fi
done <<< "${Pages}"

echo "groff_gate: ${Checked} page(s) checked, ${Failed} real failure(s), ${Stylised} style-only (tolerated)."

if [[ ${Failed} -gt 0 ]]; then
  echo -e "groff_gate: FAILING PAGES:${Failed_Pages}" >&2
  exit 1
fi
exit 0
