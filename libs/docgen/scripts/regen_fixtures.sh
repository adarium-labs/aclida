#!/usr/bin/env bash
# =============================================================================
#  regen_fixtures.sh - Regenerate the aclida-doc golden fixtures
#
#  Part of the aclida_docgen tool crate (MAN-PAGE-GEN).
#  Req coverage: REQ-MAN-006 (real-producer fixtures, no-auto-overwrite
#  regeneration), REQ-MAN-003 (standalone tool; examples pattern).
#
#  What it does:
#    1. Builds the three REAL producers (libs/cli examples) and the
#       aclida-doc tool binary.
#    2. Runs each producer's hidden `__dump-registry` subcommand and
#       snapshots its dump into test-data/dumps/<producer>.json
#       (dumps are INPUTS; they are regenerated freely, and a diffstat
#       is printed so the reviewed commit shows the drift).
#    3. Re-renders BOTH formats from the fresh dumps via aclida-doc and
#       writes test-data/goldens/{man,markdown}/<producer>/<page>.<ext>.
#       Goldens are OUTPUT contract files: they are rewritten ONLY with
#       --force (byte drift is always a reviewed decision, REQ-MAN-006 /
#       REQ-MKDN-002).
#
#  Usage:
#      scripts/regen_fixtures.sh              # refresh dumps; render goldens
#                                             # to a comparison directory only
#      scripts/regen_fixtures.sh --force      # ALSO overwrite the pinned
#                                             # goldens (review the diff!)
#
#  Notes:
#    * Dumps/goldens are rendered with --date 2026-09-24 (SOURCE_DATE_EPOCH-
#      class determinism): the AUnit golden tests pin the same date, so
#      test bytes == regen bytes.
#    * Committing refreshed fixtures without `git diff` review defeats the
#      point of this script - do not wire it into any automatic pipeline.
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRATE_DIR="$(cd "${HERE}/.." && pwd)"
REPO_ROOT="$(cd "${CRATE_DIR}/../.." && pwd)"

FORCE=0
if [[ "${1:-}" == "--force" ]]; then
  FORCE=1
elif [[ $# -gt 0 ]]; then
  echo "usage: regen_fixtures.sh [--force]" >&2
  exit 1
fi

PINNED_DATE="2026-09-24"
DUMPS_DIR="${CRATE_DIR}/test-data/dumps"
GOLDENS_DIR="${CRATE_DIR}/test-data/goldens"
TMP_GOLDENS_DIR="$(mktemp -d /tmp/aclida-doc-goldens.XXXXXX)"
trap 'rm -rf "${TMP_GOLDENS_DIR}"' EXIT

mkdir -p "${DUMPS_DIR}"

# -----------------------------------------------------------------------------
echo "==> Building aclida-doc (tool under test)"
(cd "${CRATE_DIR}" && alr build)

TOOL_BIN="${CRATE_DIR}/bin/aclida-doc"
if [[ ! -x "${TOOL_BIN}" ]]; then
  echo "ERROR: aclida-doc binary not found at ${TOOL_BIN}" >&2
  exit 1
fi

#   producer name -> example directory under libs/cli/examples
#   (bash 3.2 on macOS lacks associative arrays; plain case dispatch).
producer_dir () {
  case "$1" in
    showcase_app)      echo "showcase_app" ;;
    doc_producer_demo) echo "doc_producer_demo" ;;
    hello_world)       echo "hello_world" ;;
  esac
}

#  True when the file holds exactly one JSON document (jq, else python3).
is_json_document () {
  if command -v jq > /dev/null 2>&1; then
    [[ "$(jq -s 'length' "$1" 2> /dev/null)" == "1" ]]
  elif command -v python3 > /dev/null 2>&1; then
    python3 -c 'import json, sys; json.load(open(sys.argv[1], encoding="utf-8"))' "$1" 2> /dev/null
  else
    echo "ERROR: neither jq nor python3 is available to check the dumps." >&2
    return 1
  fi
}

dump_failed=0
for Producer in showcase_app doc_producer_demo hello_world; do
  Example="$(producer_dir "${Producer}")"
  Example_Dir="${REPO_ROOT}/libs/cli/examples/${Example}"
  if [[ ! -d "${Example_Dir}" ]]; then
    echo "  SKIP ${Producer}: producer example not present at ${Example_Dir}" >&2
    dump_failed=1
    continue
  fi

  echo "==> Building + dumping producer ${Producer}"
  (cd "${Example_Dir}" && alr build >&2)

  Prod_Bin="$(find "${Example_Dir}/bin" -maxdepth 2 -type f -name "${Producer}" 2>/dev/null | head -1 || true)"
  if [[ -z "${Prod_Bin}" ]]; then
    Prod_Bin="$(find "${Example_Dir}/bin" -maxdepth 3 -type f -perm +111 2>/dev/null | head -1 || true)"
  fi
  if [[ -z "${Prod_Bin}" ]]; then
    echo "  ERROR: no executable found under ${Example_Dir}/bin" >&2
    dump_failed=1
    continue
  fi

  Dump_File="${DUMPS_DIR}/${Producer}.json"
  "${Prod_Bin}" __dump-registry > "${Dump_File}"
  echo "  wrote ${Dump_File} ($(wc -c < "${Dump_File}") bytes)"

  #  The dump must be ONE JSON document: anything else the producer printed
  #  on standard output (a demo, a trace) makes it invalid.  Fail loudly; the
  #  file is kept as written for inspection, never cleaned up silently.
  if ! is_json_document "${Dump_File}"; then
    echo "  ERROR: ${Dump_File} is not a JSON document: ${Producer} wrote" >&2
    echo "         something else on standard output before or after the dump." >&2
    dump_failed=1
  fi
done

if [[ ${dump_failed} -ne 0 ]]; then
  echo "ERROR: one or more producers are missing or wrote an invalid dump; dumps are incomplete." >&2
  exit 1
fi

# -----------------------------------------------------------------------------
#  Renders one format for one producer from the pinned dump and either
#  overwrites the pinned tree (--force) or reports drift (default).
render_format () {
  local Producer="$1"
  local Format="$2"
  local Tree="$3"
  local Ext_Glob="$4"
  local Render_Dir="${TMP_GOLDENS_DIR}/${Tree}/${Producer}"
  mkdir -p "${Render_Dir}"

  echo "==> Rendering ${Tree} goldens for ${Producer} (date ${PINNED_DATE})"
  "${TOOL_BIN}" --format "${Format}" --output-dir "${Render_Dir}" \
                --date "${PINNED_DATE}" \
                --input "${DUMPS_DIR}/${Producer}.json"

  local Target_Dir="${GOLDENS_DIR}/${Tree}/${Producer}"
  if [[ ${FORCE} -eq 1 ]]; then
    mkdir -p "${Target_Dir}"
    #  Remove stale pages so removed commands do not linger as golden files.
    find "${Target_Dir}" -type f -name "${Ext_Glob}" -maxdepth 1 -delete
    cp "${Render_Dir}"/* "${Target_Dir}"/
    echo "  OVERWROTE ${Target_Dir} (--force: review with git diff before committing!)"
  else
    mkdir -p "${Target_Dir}"
    local Copy_Status=0
    for Page in "${Render_Dir}"/*; do
      local Page_Name; Page_Name="$(basename "${Page}")"
      if [[ -f "${Target_Dir}/${Page_Name}" ]]; then
        if ! cmp -s "${Page}" "${Target_Dir}/${Page_Name}"; then
          echo "  DRIFT: ${Tree}/${Producer}/${Page_Name} differs from the pinned golden" >&2
          echo "        (compare ${Page} with ${Target_Dir}/${Page_Name})" >&2
          Copy_Status=1
        fi
      else
        echo "  NEW page ${Tree}/${Producer}/${Page_Name} (no pinned golden yet)" >&2
      fi
    done
    if [[ ${Copy_Status} -ne 0 ]]; then
      echo "  Goldens did NOT change. Re-run with --force AFTER reviewing the drift." >&2
    else
      echo "  Goldens unchanged."
    fi
  fi
}

for Producer in showcase_app doc_producer_demo hello_world; do
  render_format "${Producer}" man      man      "*.[0-9]"
  render_format "${Producer}" markdown markdown "*.md"
done

# -----------------------------------------------------------------------------
echo "==> Diffstat of refreshed dumps (for the reviewed commit):"
(cd "${REPO_ROOT}" && git diff --stat -- libs/docgen/test-data/dumps || true)

echo ""
echo "Remember (REQ-MAN-006 / REQ-MKDN-002): regenerated GOLDENS are a reviewed, explicit act."
echo "Run scripts/groff_gate.sh and scripts/markdown_lint.sh afterwards to check the goldens."
