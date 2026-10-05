# Requirements migration map

StrictDoc requirements (`docs/requirements/**/*.sdoc`, UIDs `FUNC-*`, `REQ-*`,
`NFR-*`, `VIS-*`) migrated to EARS YAML (`requirements/hlr/*.yaml`,
`requirements/llr/*.yaml`, ids `<stem>.<n>`), checked by the GNAT Foundry
requirements engine vendored under `engine/requirements`.

This file is **generated** by `tools/migration_check.py --map`; do not edit it
by hand. The facts live in the corpus: each migrated statement carries
`meta.legacy` (the legacy UIDs it migrates), `meta.priority` (MoSCoW),
`meta.status` (audited: `implemented` / `approved` / `draft`), and, whenever
the mapping is not one-to-one, `meta.decision` (why the merge, split or
synthesized statement exists). Legacy UIDs that migrate to no statement are
recorded in `requirements/legacy_dispositions.yaml` with a target and a
reason. The checker exits non-zero on anything lost, any unexplained merge or
split, any untracked statement, and any status or priority outside the
vocabulary.

## Reading the tables

| Disposition | Meaning |
|---|---|
| `1:1` | one legacy UID became one statement |
| `split` | one legacy UID became several statements (independent behaviors or several *shall*s); each target states the decision |
| `merge` | several legacy UIDs became one statement; the statement states the decision |
| `absorbed` | vision-level text absorbed into `requirements/conops.md`; the target is the leaf |
| `covered_by` | already stated by another requirement; the target is that statement |
| `retired` | dropped on purpose; the reason says why |

**Status audit.** The new status is established against the code, not copied
from the legacy field: `implemented` when the behavior exists in
`libs/*/src` (the legacy `@relation` tags, the trace matrix and the tests are
the evidence), `approved` when the requirement is accepted but the behavior
is absent, `draft` otherwise. A statement whose status could not be
established keeps the most conservative reading and says so in
`meta.status_note` (`undetermined: …`); the summary lists them.

**Layering.** Every legacy requirement is an LLR statement (`llr_*`),
parents of other legacy requirements included (the legacy `RELATIONS:
Parent` link survives as `meta.legacy_parent`); LLRs carry `verification`
and `implemented_by` and trace to an HLR through `parent_req`. The HLR layer
(`hlr_*`) is a thin set of synthesized umbrella statements per domain,
phrased as observable behavior and traced to the CONOPS; they carry no
legacy UID (`meta.origin: synthesized`) and appear in their own table.

**CONOPS §7.2 oracle (byte-identical output).** Held by `tools/run_e2e.sh
--all-backends`: the bbt scenarios under `libs/*/examples/*/tests/*.md` and
`libs/docgen/tests/e2e/*.md` run against the five anystrings backends with
the same expected text, so a divergence between backends fails the run; the
renderer golden tests under `libs/cli/tests/src` pin the bytes on the
default backend. The in-process layer's expected outputs are the second
half of the evidence.

**Numbering gap.** The legacy vision document holds VIS-001, VIS-002,
VIS-003, VIS-010, VIS-011, VIS-012 and VIS-013; VIS-004 to VIS-009 never
existed. All seven are dispositioned below.
