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

## Summary

```
legacy in scope: 478  1:1 370  split 75  merged 17  disposed 16  lost 0
statements: 856 (hlr 118, llr 738)
status: approved=72, draft=4, implemented=779, retired=1
status transitions (legacy -> new): Approved -> approved: 14, Approved -> implemented: 336, Draft -> approved: 2, Draft -> draft: 3, Draft -> implemented: 124, Implemented -> approved: 4, Implemented -> implemented: 113, Verified -> approved: 4, Verified -> implemented: 1
status undetermined (meta.status_note): 0
violations: 0
```

## `01-vision.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| VIS-001 | Approved | Must | absorbed | CONOPS §1.1 | — | Framework purpose (clap/cobra/commander/optparse-applicative lineage) is the single-declaration concept of §1.1 and the governing sources of §0; a vision statement, not a verifiable requirement. |
| VIS-002 | Approved | Must | absorbed | CONOPS §7.1 | — | Target audience (safety-critical Ada teams, maintainers, tool authors) motivates the trust basis of §7.1 and the embedder actor of §1.1; not verifiable as a requirement. |
| VIS-003 | Approved | Must | absorbed | CONOPS §7.2 | — | Modular mono-repository of independently usable crates is stated in §7.2; the crate list it named (prompts, console, progress) is superseded by the actual crates and the non-goals of §8.1. |
| VIS-010 | Approved | Must | absorbed | CONOPS §1.1 | — | Ease of use (single declaration, defaults, progressive complexity) is the embedder concept of §1.1; qualitative, not verifiable as written. |
| VIS-011 | Approved | Must | absorbed | CONOPS §3.1 | — | Safety and reliability: typed values (§3.1), captured handles (§3.4), no run-time errors and SPARK (§7.1); each verifiable part lives in the FUNC-VAL / FUNC-HCAA / NFR-SPARK requirements that trace to those leaves. |
| VIS-012 | Approved | Must | absorbed | CONOPS §7.3 | — | Performance targets are the guidance leaf §7.3; the measurable figures are the NFR-PERF requirements that trace to it. |
| VIS-013 | Approved | Must | absorbed | CONOPS §6.1 | — | Extensibility (hooks, plug-in points, stable API) is the lifecycle concept of §6.1; the hook requirements FUNC-HOOK-* trace to it. |

## `02-functional/cli/cmd-prerequisites.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-CMD-016 | Approved | Must | 1:1 | `llr_2_cmd_prerequisites.1` | implemented |  |
| FUNC-CMD-017 | Approved | Must | 1:1 | `llr_2_cmd_prerequisites.2` | implemented |  |
| FUNC-CMD-018 | Approved | Should | 1:1 | `llr_2_cmd_prerequisites.3` | implemented |  |
| FUNC-CMD-019 | Approved | Must | 1:1 | `llr_2_cmd_prerequisites.4` | implemented |  |
| FUNC-CMD-020 | Approved | Should | 1:1 | `llr_2_cmd_prerequisites.5` | implemented |  |
| FUNC-CMD-021 | Approved | Could | 1:1 | `llr_2_cmd_prerequisites.6` | implemented |  |

## `02-functional/cli/cmd.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-CMD-001 | Implemented | Must | 1:1 | `llr_1_cmd.1` | implemented |  |
| FUNC-CMD-002 | Implemented | Should | 1:1 | `llr_1_cmd.2` | implemented |  |
| FUNC-CMD-008 | Implemented | Should | 1:1 | `llr_1_cmd.8` | implemented |  |
| FUNC-CMD-003 | Implemented | Should | 1:1 | `llr_1_cmd.3` | implemented |  |
| FUNC-CMD-004 | Implemented | Must | 1:1 | `llr_1_cmd.4` | implemented |  |
| FUNC-CMD-005 | Implemented | Should | 1:1 | `llr_1_cmd.5` | implemented |  |
| FUNC-CMD-006 | Draft | Must | 1:1 | `llr_1_cmd.6` | implemented | amended (human decision 2026-10-14, W5-Q1): the KI-026 rule is restricted to roots that declare at least one sub-command of their own, following clap/cobra; the built-in help and version sub-commands are not registered on a leafless root, while the completion command stays reachable.  Supersedes the "built-ins included" wording of the 2026-09-30 amendment. |
| FUNC-CMD-007 | Implemented | Should | 1:1 | `llr_1_cmd.7` | implemented |  |
| FUNC-CMD-009 | Implemented | Must | 1:1 | `llr_1_cmd.9` | implemented |  |
| FUNC-CMD-010 | Implemented | Must | 1:1 | `llr_1_cmd.10` | implemented |  |
| FUNC-CMD-011 | Implemented | Must | 1:1 | `llr_1_cmd.11` | implemented |  |
| FUNC-CMD-012 | Implemented | Must | 1:1 | `llr_1_cmd.12` | implemented |  |
| FUNC-CMD-013 | Implemented | Should | 1:1 | `llr_1_cmd.13` | implemented | amended (human decision 2026-10-14, W5-Q1): the built-in help sub-command exists only on a root that declares at least one sub-command of its own (llr_1_cmd.6). |
| FUNC-CMD-014 | Implemented | Should | 1:1 | `llr_1_cmd.14` | implemented | amended (human decision 2026-10-14, W5-Q1): the built-in version sub-command exists only on a root that declares at least one sub-command of its own (llr_1_cmd.6). |
| FUNC-CMD-015 | Implemented | Should | 1:1 | `llr_1_cmd.15` | implemented | amended (human decision 2026-10-14, follow-up D): the conflict detection was one-time (command tree initialization); it is now re-evaluated on every Run and resolved per command level, so a user -h/-V declared after an earlier Run takes precedence exactly as if it had been declared before the first Run, and a child's declaration never moves an ancestor's built-in help. |
| FUNC-CMD-022 | Approved | Should | 1:1 | `llr_1_cmd.16` | implemented |  |

## `02-functional/cli/command-ir-json-dump.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| REQ-IRJSON-001 | Implemented | Must | split | `llr_21_command_ir_json_dump.1`, `llr_21_command_ir_json_dump.2`, `llr_21_command_ir_json_dump.3` | implemented | split: the package/entry-point and schema-fidelity contract is independent of the dependency policy and the feed mechanism |
| REQ-IRJSON-002 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.4` | implemented |  |
| REQ-IRJSON-003 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.5` | implemented | human decision 2026-11-24, P7e-2b (command graph closed, clap/cobra): the depth cap bounds the emitted depth only, the root at level 1; the path of a command is never truncated. The dumper's visited set is removed: the registry is a tree by construction (llr_1_cmd.63). |
| REQ-IRJSON-004 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.6` | implemented |  |
| REQ-IRJSON-005 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.7` | implemented |  |
| REQ-IRJSON-006 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.8` | implemented |  |
| REQ-IRJSON-007 | Implemented | Must | split | `llr_21_command_ir_json_dump.9`, `llr_21_command_ir_json_dump.10` | implemented | split: the dialect rule is independent of the coverage-audit process obligation |
| REQ-IRJSON-008 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.11` | implemented |  |
| REQ-IRJSON-009 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.12` | implemented | 2026-11-25 P7e-1c: normalization at the anystrings ingress/conversion (pin 914f551) |
| REQ-IRJSON-010 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.13` | implemented |  |
| REQ-IRJSON-011 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.14` | implemented |  |
| REQ-IRJSON-012 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.15` | implemented |  |
| REQ-IRJSON-013 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.16` | implemented |  |
| REQ-IRJSON-014 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.17` | implemented |  |
| REQ-IRJSON-015 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.18` | implemented |  |
| REQ-IRJSON-016 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.19` | implemented |  |
| REQ-IRJSON-017 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.20` | implemented |  |
| REQ-IRJSON-018 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.21` | implemented | ADR-0043 D16d: x-aclida-implicit-value is emitted whenever an implicit value is declared, even an empty one |
| REQ-IRJSON-019 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.22` | implemented | human decision A, P7e-1 (2026-11-24): a typed entity announces its kind through Get_Type_Info, and the emitted form is guaranteed by the type: float digits are a Positive, and the values array and each value's image are always emitted (empty when undeclared) for an enumeration |
| REQ-IRJSON-020 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.23` | implemented | amended (human decision 2026-10-14, W5-Q1): the help and version commands are marked only when registered, i.e. on a root that declares at least one sub-command of its own. P7e-2b (human decision 2026-11-24, command graph closed): a per-command hook's path is complete at any depth (no step cap). |
| REQ-IRJSON-021 | Implemented | Must | 1:1 | `llr_21_command_ir_json_dump.24` | implemented | amended: Track 2 A14 (Q14 / RRJ-F3) — the severity member lists all three framework levels (``error`` / ``warning`` / ``fatal``), matching the serializer's three-level emission since the Track 2 A8 Fatal severity. P7e-2b (human decision 2026-11-24, command graph closed): the reference path is complete at any depth (no step cap).
 P7e-1b (human decision 2026-11-24, closed descriptions): the operator
 fixes the operands (r12) and a composite lists exactly its children
 (r13); the JSON format is unchanged. |
| REQ-IRJSON-022 | Implemented | Should | 1:1 | `llr_21_command_ir_json_dump.25` | implemented | absorbed: the x-aclida-builtin-role values, their glosses and the shortcut-children rule from llr_14_doc_facts.4 (FUNC-DOCF-004); the info and command IR shapes are stated here only (trimmed from llr_14_doc_facts.1-.4, which keep the declaration API) |

## `02-functional/cli/config.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-CONF-001 | Implemented | Must | merge | `llr_19_config.1` | approved | merged: FUNC-CONF-001 (one centralised Aclida.Defaults surface replacing magic numbers and strings) was the umbrella of this package rule. amended (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answers A1 and A6): Aclida.Defaults keeps constants, the terminal width and the exit codes; the Defaults_Configuration record, its Config variable, String_Default_Func, the *_Default text functions, the Defaults_Category enumeration and the Help_Styles variable are removed; framework texts are i18n msgids (llr_16_i18n). |
| FUNC-CONF-002 | Implemented | Must | merge | `llr_19_config.1` | approved | merged: FUNC-CONF-001 (one centralised Aclida.Defaults surface replacing magic numbers and strings) was the umbrella of this package rule. amended (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answers A1 and A6): Aclida.Defaults keeps constants, the terminal width and the exit codes; the Defaults_Configuration record, its Config variable, String_Default_Func, the *_Default text functions, the Defaults_Category enumeration and the Help_Styles variable are removed; framework texts are i18n msgids (llr_16_i18n). |
| FUNC-CONF-003 | Implemented | Should | 1:1 | `llr_19_config.2` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answers A1 and A4): the mutable Config : Defaults_Configuration record with String_Default_Func fields is replaced by the single process-wide Terminal_Width variable (ADR-0016 unchanged apart from the name); every other tunable is per root (llr_19_config.3, .8, .13). |
| FUNC-CONF-010 | Verified | Must | 1:1 | `llr_19_config.3` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the help-layout knobs become the per-root range-constrained Help_Layout record snapshotted into the help document; Option_Width is removed (the left column is sized from content and capped); Default_Definition_List_Gap and Default_Width_Cap_Percent are renamed Default_Column_Gap and Default_Left_Column_Cap_Percent; the renderer's hard-coded indent 2, gap 2 and cap 40 are replaced by the document's layout. |
| FUNC-CONF-013 | Verified | Should | 1:1 | `llr_19_config.4` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A4): the setting is the Terminal_Width variable instead of the Config.Terminal_Width field; verification promoted from review to test (a forced width of 45 renders like Width => 45). |
| FUNC-CONF-011 | Verified | Must | retired | ADR-0037; llr_19_config.5 | — | Section titles, usage tags and the usage prefix are no longer run-time String_Default_Func fields: two override paths for one text conflicted (a Config override changed the msgid and silently broke translation). They are fixed published msgids replaced only through the translation function (A1, A3). |
| FUNC-CONF-012 | Verified | Should | retired | ADR-0037; llr_19_config.6 | — | The annotation prefix and suffix fields were read only on the translation-installed branch and made the msgid set run-time dependent; the annotation templates become fixed literals (A1, A3). |
| FUNC-CONF-020 | Verified | Must | retired | ADR-0037; llr_19_config.7 | — | The Msg_* error templates were never read: the error factories already use the published msgids, replaceable through the translation function (A1). |
| FUNC-CONF-021 | Verified | Should | 1:1 | `llr_19_config.8` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the suggestion thresholds were frozen into package constants at elaboration and Max_Suggestions was ignored; they become the per-root range-constrained Suggestion_Policy read at report time. Max_Error_Length and Max_Substitutions are removed (no consumer); Max_String_Length becomes the compile-time capacity Max_Suggestion_Input_Length (llr_19_config.10). |
| FUNC-CONF-030 | Verified | Should | retired | ADR-0037; llr_19_config.9 | — | Max_Completion_Items was frozen at elaboration and never used; completion results are unbounded, no surveyed framework caps candidates and the shells page them (A5). |
| FUNC-CONF-040 | Implemented | Must | 1:1 | `llr_19_config.10` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): adds Max_Suggestion_Input_Length, which replaces the run-time Config.Max_String_Length field that could never reach the generic formal it fed. |
| FUNC-CONF-051 | Verified | Should | 1:1 | `llr_19_config.11` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A2): the never-read Builtin_Help_Long / Builtin_Version_Long fields are removed; the builder reads the names from the real built-in flags (renaming or disabling a built-in is a possible later roadmap item); the built-in descriptions become inventory msgids (llr_19_config.5). |
| FUNC-CONF-052 | Verified | Could | 1:1 | `llr_19_config.12` | implemented |  |

## `02-functional/cli/constrained-enumerations.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-CE-001 | Approved | Must | split | `llr_11_constrained_enumerations.1`, `llr_11_constrained_enumerations.2`, `llr_11_constrained_enumerations.3`, `llr_11_constrained_enumerations.4` | implemented | split: registration, resolution, pipeline integration and scope are independent behaviors |
| FUNC-CE-002 | Implemented | Should | split | `llr_11_constrained_enumerations.5`, `llr_11_constrained_enumerations.6`, `llr_11_constrained_enumerations.7`, `llr_11_constrained_enumerations.8` | implemented | split: registration, the no-regression baseline, the help display and the display-only/scope rules are independent behaviors |

## `02-functional/cli/constrained-strings.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-CS-001 | Approved | Must | 1:1 | `llr_10_constrained_strings.1` | implemented |  |
| FUNC-CS-002 | Approved | Must | 1:1 | `llr_10_constrained_strings.2` | implemented |  |
| FUNC-CS-003 | Approved | Must | 1:1 | `llr_10_constrained_strings.3` | implemented |  |
| FUNC-CS-004 | Approved | Must | 1:1 | `llr_10_constrained_strings.4` | implemented |  |
| FUNC-CS-005 | Approved | Must | 1:1 | `llr_10_constrained_strings.5` | implemented | KI-046 H, 2026-11-18: length bounds count code points |
| FUNC-CS-006 | Approved | Must | 1:1 | `llr_10_constrained_strings.6` | implemented |  |
| FUNC-CS-007 | Approved | Must | 1:1 | `llr_10_constrained_strings.7` | implemented |  |
| FUNC-CS-008 | Approved | Must | 1:1 | `llr_10_constrained_strings.8` | implemented | KI-046 H, 2026-11-18: length bounds count code points |
| FUNC-CS-009 | Approved | Should | 1:1 | `llr_10_constrained_strings.9` | implemented | KI-046 H, 2026-11-18: length bounds count code points |
| FUNC-CS-010 | Approved | Must | 1:1 | `llr_10_constrained_strings.10` | implemented |  |
| FUNC-CS-011 | Approved | Must | 1:1 | `llr_10_constrained_strings.11` | implemented |  |
| FUNC-CS-012 | Approved | Should | 1:1 | `llr_10_constrained_strings.12` | implemented |  |
| FUNC-CS-013 | Approved | Should | 1:1 | `llr_10_constrained_strings.13` | implemented |  |

## `02-functional/cli/diagnostics.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-DIAG-001 | Draft | Must | 1:1 | `llr_15_diagnostics.1` | implemented |  |
| FUNC-DIAG-002 | Draft | Must | 1:1 | `llr_15_diagnostics.2` | implemented |  |
| FUNC-DIAG-003 | Draft | Must | 1:1 | `llr_15_diagnostics.3` | implemented |  |
| FUNC-DIAG-004 | Draft | Must | 1:1 | `llr_15_diagnostics.4` | implemented |  |
| FUNC-DIAG-005 | Draft | Must | 1:1 | `llr_15_diagnostics.5` | implemented |  |
| FUNC-DIAG-006 | Draft | Must | 1:1 | `llr_15_diagnostics.6` | implemented |  |
| FUNC-DIAG-007 | Draft | Must | split | `llr_15_diagnostics.7`, `llr_15_diagnostics.14` | implemented | A86 (human, 2026-10-13): split — the sensitive-value excerpt redaction is llr_15_diagnostics.14; the mandatory span contract in this statement is unchanged ; KI-048 P7d-2g (human, 2026-11-23): requires, implies and co-occurring give one insertion span for the rule and one help line naming every missing argument in declaration order, replacing a help line for each missing argument (LLR amended to the code) ; KI-048 P7d-2g (human, 2026-11-23): with several forbidden arguments present, the primary span is on the first in command-line order and a secondary span on each other one (the code uses rule order: production defect D-c) ; KI-048 P7d-2g (human, 2026-11-23): with several requiring options, the primary span is on the first in command-line order and a secondary span on each other one (the code uses rule order: production defect D-c) ; KI-048 P7e-11 (human, 2026-11-23, study § 0.1 Span decisions; implemented 2026-11-26): the code now follows the statement for several forbidden and several requiring arguments (D-c), the insertion span is primary for a value condition with a missing argument even with a With_Message text (D-d), and a value condition with neither a forbidden nor a missing argument states the condition first with the value as primary span (D-e, bullet 3 wording) ; D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md); A86 (human, 2026-10-13): sensitive values redacted in the diagnostic excerpt (PROV-SENS re-review 3); A89 (human, 2026-10-13): pre-bind redaction, display-width aligned carets; A91 (human, 2026-10-13): parser-attributed redaction + conservative fallback; A92 (human, 2026-10-13): whole-tail fallback + scoped positional redaction |
| FUNC-DIAG-008 | Draft | Must | 1:1 | `llr_15_diagnostics.8` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the fixed bounds 3 / 3 become the root's Suggestion_Policy (defaults unchanged); verification promoted to test (the policy tests observe the help lines of the diagnostic). |
| FUNC-DIAG-009 | Draft | Must | 1:1 | `llr_15_diagnostics.9` | implemented |  |
| FUNC-DIAG-010 | Draft | Must | 1:1 | `llr_15_diagnostics.10` | implemented |  |
| FUNC-DIAG-011 | Draft | Must | 1:1 | `llr_15_diagnostics.11` | implemented |  |
| FUNC-DIAG-012 | Draft | Must | 1:1 | `llr_15_diagnostics.12` | implemented | KI-048 P7e D-g (human decision 2026-11-23: a deprecated positional warns argument like click): the positional case is `argument '{0}' is deprecated`; option and command texts unchanged. |
| FUNC-DIAG-013 | Draft | Should | 1:1 | `llr_15_diagnostics.13` | implemented |  |

## `02-functional/cli/doc-facts.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-DOCF-001 | Implemented | Should | 1:1 | `llr_14_doc_facts.1` | implemented |  |
| FUNC-DOCF-002 | Implemented | Should | 1:1 | `llr_14_doc_facts.2` | implemented |  |
| FUNC-DOCF-003 | Implemented | Should | 1:1 | `llr_14_doc_facts.3` | implemented |  |
| FUNC-DOCF-004 | Implemented | Should | 1:1 | `llr_14_doc_facts.4` | implemented |  |

## `02-functional/cli/env-prefix-binding.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| REQ-ENVPREF-001 | Approved | Must | split | `llr_18_env_prefix_binding.1`, `llr_18_env_prefix_binding.2`, `llr_18_env_prefix_binding.3`, `llr_18_env_prefix_binding.4`, `llr_18_env_prefix_binding.5` | implemented | split: the existence and position of the environment-binding phase is separate from name resolution, binding semantics and precedence; split: effective-name resolution is a distinct step from the binding behaviour it feeds; split: the per-value binding semantics delegated to FUNC-SHELL-002 are a distinct behaviour; merged: FUNC-SHELL-002-B duplicated the opt-in prefix derivation and the explicit-mapping precedence (its derivation rule and APP_FOO_BAR example are kept here); split: explicit-name precedence and the empty-prefix fall-through are a precedence rule; A2 (human, 2026-11-30, lot 3 sub-lot 3-A): KEEP full Unicode uppercase derivation for env names (straße → STRASSE, as click), specified in llr_18.4 and tested; embedders wanting a portable POSIX name declare it explicitly.; split: the runtime-effect guarantee and the standalone-entity exclusion are distinct from the resolution mechanics |
| REQ-ENVPREF-002 | Approved | Must | split | `llr_18_env_prefix_binding.6`, `llr_18_env_prefix_binding.7`, `llr_18_env_prefix_binding.8` | implemented | split: the single-source-of-truth property is separate from the removal of the parallel derivation and the regression guard; split: eliminating the duplicate derivation is a distinct refactoring obligation; split: the byte-stability regression guard is a separate verifiable property |

## `02-functional/cli/env.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-ENV-001 | Approved | Must | 1:1 | `llr_17_env.1` | implemented |  |
| FUNC-ENV-002 | Approved | Must | 1:1 | `llr_17_env.2` | implemented |  |
| FUNC-ENV-003 | Approved | Must | merge | `llr_17_env.26` | implemented | merged: FUNC-ENV-003 (binding failures reported, never silently discarded or defaulted) and FUNC-ENV-006 (reuse of the constrained conversion pipeline; no silent correction of a rejected value) restated steps of this sequence; the old 'Aclida.Results result chain' wording is met by the binding-phase diagnostic (Q-R2); split: the binding-phase resolution sequence is separate from the handler-context availability guarantee |
| FUNC-ENV-004 | Draft | Must | split | `llr_17_env.3`, `llr_17_env.4`, `llr_17_env.5`, `llr_17_env.6` | implemented | split: the three-state distinction is independent of the per-state binding responses; split: default fallback, optional absence and mandatory failure are distinct responses to the Unset state; split: the Empty state has its own default and opt-in behaviour; split: the Boolean amendment (KI-028 point 3) fixes the reported value source separately from the general Unset/Empty rules |
| FUNC-ENV-005 | Approved | Must | split | `llr_17_env.7`, `llr_17_env.8`, `llr_17_env.9` | implemented | merged: the FUNC-ENV-009 statement on the entity-level count (One_Or_More mandatory, Zero_Or_More optional) duplicated this arity contract; split: the mandatory arity contract is independent of the optional and compound-rule parts; split: the optional single-value contract is a distinct arity case; split: compound mandatory-if rules are delegated to the validation framework, a separate mechanism from arity enforcement |
| FUNC-ENV-006 | Approved | Must | merge | `llr_17_env.26` | implemented | merged: FUNC-ENV-003 (binding failures reported, never silently discarded or defaulted) and FUNC-ENV-006 (reuse of the constrained conversion pipeline; no silent correction of a rejected value) restated steps of this sequence; the old 'Aclida.Results result chain' wording is met by the binding-phase diagnostic (Q-R2); split: the binding-phase resolution sequence is separate from the handler-context availability guarantee |
| FUNC-ENV-007 | Approved | Must | split | `llr_17_env.10`, `llr_17_env.11`, `llr_17_env.12`, `llr_17_env.13` | implemented | split: mode selection is a separate declaration-time behaviour from the per-mode parsing rules; split: value-parsing literals, alias groups and rejection are one parsing mode; presence-based mode is separate; split: the synthesis-through-the-pipeline mechanism is distinct from the interpretation of presence; split: the Presence_Means interpretation and its Allow_Empty_Env interaction are a distinct behaviour |
| FUNC-ENV-008 | Draft | Must | split | `llr_17_env.14`, `llr_17_env.15`, `llr_17_env.23` | implemented | split: the non-sensitive content rule is separate from the sensitive masking rule and the option-bound amendment; split: the option-bound amendment (KI-028 point 2) extends the attribution rule beyond standalone entities; merged: the FUNC-ENV-008 statement on sensitive binding-phase errors duplicated this masking rule; split: masking in diagnostics is independent of masking in help and of raw-value retention. T3-6c 2026-11-13 (Terra review P1-a): the callback-error diagnostic of a validator that raised on a sensitive argument shows the redaction marker instead of the exception message (llr_9_val.33) |
| FUNC-ENV-009 | Approved | Must | split | `llr_17_env.7`, `llr_17_env.16`, `llr_17_env.17` | implemented | merged: the FUNC-ENV-009 statement on the entity-level count (One_Or_More mandatory, Zero_Or_More optional) duplicated this arity contract; split: the mandatory arity contract is independent of the optional and compound-rule parts; split: the decoding-and-conversion pipeline is distinct from the delimiter declaration and the entity-level count semantics; split: the delimiter source and the prohibition of shell/CLI separators are a distinct constraint |
| FUNC-ENV-010 | Approved | Must | split | `llr_17_env.18`, `llr_17_env.19`, `llr_17_env.20`, `llr_17_env.21`, `llr_17_env.22`, `llr_17_env.24`, `llr_17_env.31` | implemented | split: section enablement and construction are independent of the section's placement, grouping and entry rendering; split: placement and the supplementary info line are layout concerns separate from grouping and entry content; amended (Track 2 A23 / ADR-0036): Help_Section is private in the help extension contract v2, so the info line is named by the facade query Description_Of (llr_12_help.23) instead of the record field; split: category grouping is independent of placement and per-entry content; Track 2 W2-RH N4 (A7): the uncategorised group renders first (clap-like order), the text corrected to match Sort_Groups; amended (Track 2 A23 / ADR-0036): Section_Group is private in the help extension contract v2, so the group fields are named by the facade group queries (llr_12_help.24); split: per-entry column and annotation rendering is independent of grouping and visibility filtering; split: the standalone-only default and the option-bound opt-in are a content-selection policy; merged: the FUNC-ENV-010 statement on hidden and sensitive filtering duplicated this help masking (its Is_Hidden omission is kept here); split: masking in help output is a separate surface; merged: the FUNC-ENV-010 command-scope listing amendment duplicated this help scope rule (its Inheritable => True remark is kept here); split: the help scope listing is a distinct surface from the run-time binding scope |
| FUNC-ENV-011 | Approved | Must | split | `llr_17_env.23`, `llr_17_env.24`, `llr_17_env.25`, `llr_17_env.34` | implemented | merged: the FUNC-ENV-008 statement on sensitive binding-phase errors duplicated this masking rule; split: masking in diagnostics is independent of masking in help and of raw-value retention. T3-6c 2026-11-13 (Terra review P1-a): the callback-error diagnostic of a validator that raised on a sensitive argument shows the redaction marker instead of the exception message (llr_9_val.33); merged: the FUNC-ENV-010 statement on hidden and sensitive filtering duplicated this help masking (its Is_Hidden omission is kept here); split: masking in help output is a separate surface; split: raw-value retention and logging are a distinct protection from message and help masking; A55/A56 (human, 2026-10-12): sensitive option/flag-bound env values masked in help; split from .24 per RS.3 |
| FUNC-ENV-012 | Approved | Must | merge | `llr_9_val.22` | implemented | merged: FUNC-ENV-012 (typed-rule part: environment entities as constraint members) is a refinement of this declaration rule, re-scoped from 'registered on the Root_Command' to command-scoped (ADR-0034); the FUNC-ENV-012 Group_ID part (Set_Group_ID mutual-exclusion groups) is dropped without a disposition because FUNC-ENV-012 lives on here and Group_ID has no enforced semantics (ADR-0033 §11); split: scope/declaration, evaluation, the unchanged root call, the declaration precondition and the read-only queries are independent behaviors |
| FUNC-ENV-013 | Approved | Must | split | `llr_17_env.26`, `llr_17_env.27` | implemented | merged: FUNC-ENV-003 (binding failures reported, never silently discarded or defaulted) and FUNC-ENV-006 (reuse of the constrained conversion pipeline; no silent correction of a rejected value) restated steps of this sequence; the old 'Aclida.Results result chain' wording is met by the binding-phase diagnostic (Q-R2); split: the binding-phase resolution sequence is separate from the handler-context availability guarantee; split: handler-context availability is a distinct guarantee about when binding completes |
| FUNC-ENV-014 | Draft | Must | split | `llr_17_env.28`, `llr_17_env.29`, `llr_17_env.30`, `llr_17_env.31`, `llr_17_env.32`, `llr_17_env.33` | implemented | split: the declaration API is separate from scope, runtime, help and registration-check behaviours; split: the scope definition is a distinct rule from the declaration API and the run-time consequences; split: the run-time scope filtering is separate from the declaration and help rules; merged: the FUNC-ENV-010 command-scope listing amendment duplicated this help scope rule (its Inheritable => True remark is kept here); split: the help scope listing is a distinct surface from the run-time binding scope; split: the declaration precondition is independent of the scope semantics it protects; split: the documentation surfaces (IR, man, Markdown) are a distinct consumer of the declaring-command scope |

## `02-functional/cli/execution-context-narrow.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-ECN-001 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.1` | implemented |  |
| FUNC-ECN-002 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.2` | implemented |  |
| FUNC-ECN-003 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.3` | implemented |  |
| FUNC-ECN-004 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.4` | implemented |  |
| FUNC-ECN-005 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.5` | implemented |  |
| FUNC-ECN-006 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.6` | implemented |  |
| FUNC-ECN-007 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.7` | implemented |  |
| FUNC-ECN-008 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.8` | implemented |  |
| FUNC-ECN-009 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.9` | implemented |  |
| FUNC-ECN-010 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.10` | implemented |  |
| FUNC-ECN-011 | Approved | Must | 1:1 | `llr_6_execution_context_narrow.11` | implemented | ADR-0043 D2 (a Last_Wins replacement removes the superseded context entries, so the accessors see the last occurrence), D13 (the result is the private Option_Result: On_Command_Line, Has_Bound_Value, State, Source, Get_Value with a precondition), D14 (the command parser's call into the context is a run-time-checked boundary, docs/proof/boundaries.md B-OCC-1) |

## `02-functional/cli/exit-codes.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| REQ-EXIT-001 | Approved | Must | 1:1 | `llr_7_exit_codes.1` | implemented |  |
| REQ-EXIT-002 | Approved | Must | split | `llr_7_exit_codes.2`, `llr_7_exit_codes.3`, `llr_7_exit_codes.4` | implemented | split: the declaration API/storage, the last-write-wins replacement rule and the subcommand declaration path are independent behaviors. |
| REQ-EXIT-003 | Approved | Must | 1:1 | `llr_7_exit_codes.5` | implemented |  |
| REQ-EXIT-004 | Draft | Must | split | `llr_7_exit_codes.6`, `llr_7_exit_codes.7` | implemented | split: the style helper and bundle contents are independent of the replacement-ordering rule between explicit declarations and bundles. Capacity rule (precondition of Set_Exit_Code_Style) and lower bound 15 of Max_Exit_Codes added: human decision 2026-11-28 (KI-051 K1b).; split: the style helper and bundle contents are independent of the replacement-ordering rule between explicit declarations and bundles. |
| REQ-EXIT-005 | Approved | Must | 1:1 | `llr_7_exit_codes.8` | implemented |  |
| REQ-EXIT-006 | Approved | Must | split | `llr_7_exit_codes.9`, `llr_7_exit_codes.10` | implemented | split: the new section kind and its content model are independent of its ordering and participation in the per-section machinery. |
| REQ-EXIT-007 | Approved | Must | split | `llr_7_exit_codes.11`, `llr_7_exit_codes.12` | implemented | split: the rendered section format is independent of its cross-backend determinism. |
| REQ-EXIT-008 | Approved | Must | split | `llr_7_exit_codes.13`, `llr_7_exit_codes.14` | implemented | split: the unchanged runtime contract is independent of the documentation mapping convention. |
| REQ-EXIT-009 | Approved | Should | 1:1 | `llr_7_exit_codes.15` | implemented |  |

## `02-functional/cli/handler-captured-arg-access.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-HCAA-001 | Approved | Must | 1:1 | `llr_4_handler_captured_arg_access.1` | implemented |  |
| FUNC-HCAA-002 | Approved | Must | 1:1 | `llr_4_handler_captured_arg_access.2` | implemented |  |
| FUNC-HCAA-003 | Approved | Must | 1:1 | `llr_4_handler_captured_arg_access.3` | implemented |  |
| FUNC-HCAA-004 | Approved | Must | 1:1 | `llr_4_handler_captured_arg_access.4` | implemented |  |
| FUNC-HCAA-005 | Approved | Must | 1:1 | `llr_4_handler_captured_arg_access.5` | implemented |  |

## `02-functional/cli/help-topics.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| REQ-TOPIC-001 | Approved | Must | 1:1 | `llr_13_help_topics.1` | implemented |  |
| REQ-TOPIC-002 | Approved | Must | 1:1 | `llr_13_help_topics.2` | implemented |  |
| REQ-TOPIC-003 | Approved | Must | 1:1 | `llr_13_help_topics.3` | implemented |  |
| REQ-TOPIC-004 | Approved | Must | 1:1 | `llr_13_help_topics.4` | implemented |  |
| REQ-TOPIC-005 | Approved | Must | 1:1 | `llr_13_help_topics.5` | implemented |  |
| REQ-TOPIC-006 | Approved | Must | 1:1 | `llr_13_help_topics.6` | implemented | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the `Topics:` title is the builder's literal msgid (llr_19_config.5) instead of Config.Title_Topics, so Aclida.Defaults no longer implements this statement; behavior unchanged. |
| REQ-TOPIC-007 | Approved | Should | 1:1 | `llr_13_help_topics.7` | implemented |  |
| REQ-TOPIC-008 | Approved | Should | 1:1 | `llr_13_help_topics.8` | implemented |  |
| REQ-TOPIC-009 | Approved | Must | 1:1 | `llr_13_help_topics.9` | implemented |  |

## `02-functional/cli/help.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-HELP-001 | Implemented | Must | 1:1 | `llr_12_help.1` | implemented | amended (Track 2 A22): the help document is now an opaque limited owning handle (Aclida.CLI.Help.Help_Document) over a heap IR. The builder allocates the IR and fills the handle; Help.Free releases it exactly once on every path (normal and exceptional), so the 12-31 MB IR can never be placed on an application stack. The full IR view is reachable only by the framework and the internal test seam; tests use Aclida.CLI.Help.Test_Seam. amended (Track 2 A23 / W2-RL3): Section_Vector and its formal-vector instance moved to the private part of Aclida.CLI.Help, so an application can no longer declare a document-sized help object; both test seams (Help.Test_Seam, Help.Builder.Test_Seam) are compiled by the test project (libs/cli/tests/src), not shipped; Help.Renderer.Render gained the Is_Built handle precondition; the renderer releases its temporary merged Definition_List on every path. amended (Track 2 A23 / ADR-0036, help extension contract v2, design-gate answers A2 and A3): the IR records Help_Section, Section_Group, Group_List and Definition_List also moved to the private part, the definition-list layout primitives to the private child Help.List_Layout (llr_12_help.28); the builder constructs every section in place in the heap IR with no leaked temporary (llr_12_help.29); applications and tests read a built document through the public query facade (llr_12_help.22-24) instead of the Test_Seam section accessors. |
| FUNC-HELP-002 | Implemented | Should | 1:1 | `llr_12_help.2` | implemented | amended (Track 2 A20): the legacy Aclida.CLI.Help.Formatters exporter was deleted because its by-value 12-31 MB IR temporaries overflowed an 8 MiB caller stack. The terminal format is produced by Aclida.CLI.Help.Renderer from the Help IR; the man(7) and Markdown exporters live in aclida-doc (ADR-0024/0025). amended (Track 2 A22): the Help IR is held by an opaque limited owning handle; Help.Renderer renders the handle and Help.Free releases the heap IR. |
| FUNC-HELP-003 | Implemented | Should | merge | `llr_12_help.18` | implemented | merged (pass-3): FUNC-HELP-003 (an application defines usage examples rendered in the help) is the umbrella this statement details; amended: help-extension-contract-v2 A8 (human, 2026-10-10) — Get_Examples returning an Example_Vector by value (10,248 B on vss at Max_Examples = 64) is replaced by the Example_Count / Example_At queries, consistent with the ADR-0036 pull facade |
| FUNC-HELP-004 | Implemented | Could | 1:1 | `llr_12_help.3` | implemented | amended (Track 2 A23 / ADR-0036, help extension contract v2): the override mechanism is refined by llr_12_help.21-27 — a custom renderer receives the owning document handle and the section position (no longer a Help_Section by value), pulls the content through the public query facade, may reuse the default rendering through Help.Renderer.Render_Section, and returns an Aclida.Terminal.Terminal_Buffer (design-gate answer A1); reordering and hiding are unchanged. |
| FUNC-HELP-005 | Draft | Should | 1:1 | `llr_12_help.4` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-006 | Implemented | Should | 1:1 | `llr_12_help.5` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-007 | Implemented | Should | 1:1 | `llr_12_help.6` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-008 | Implemented | Should | 1:1 | `llr_12_help.7` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the deprecation indicator in the right column (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-009 | Implemented | Should | 1:1 | `llr_12_help.8` | implemented |  |
| FUNC-HELP-010 | Implemented | Should | 1:1 | `llr_12_help.9` | implemented |  |
| FUNC-HELP-011 | Implemented | Should | 1:1 | `llr_12_help.10` | implemented |  |
| FUNC-HELP-012 | Implemented | Could | 1:1 | `llr_12_help.11` | implemented |  |
| FUNC-HELP-013 | Approved | Should | 1:1 | `llr_12_help.12` | implemented |  |
| FUNC-HELP-014 | Approved | Should | 1:1 | `llr_12_help.13` | implemented |  |
| FUNC-HELP-015 | Draft | Should | 1:1 | `llr_12_help.14` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-016 | Approved | Must | 1:1 | `llr_12_help.15` | approved | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the two-column measurement and hanging-indent row rendering (Measure_Definition_Width, Render_Definition_List) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; the String_Type wrapping and padding primitives stay in Help.Layout; behavior unchanged. amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the resolved width is llr_19_config.4; indent, gap and cap come from the per-root Help_Layout copied into the document (llr_19_config.3). |
| FUNC-HELP-017 | Approved | Should | 1:1 | `llr_12_help.16` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |
| FUNC-HELP-018 | Approved | Should | 1:1 | `llr_12_help.17` | implemented |  |
| FUNC-HELP-019 | Approved | Should | merge | `llr_12_help.18` | implemented | merged (pass-3): FUNC-HELP-003 (an application defines usage examples rendered in the help) is the umbrella this statement details; amended: help-extension-contract-v2 A8 (human, 2026-10-10) — Get_Examples returning an Example_Vector by value (10,248 B on vss at Max_Examples = 64) is replaced by the Example_Count / Example_At queries, consistent with the ADR-0036 pull facade |
| FUNC-HELP-020 | Draft | Should | 1:1 | `llr_12_help.19` | implemented |  |
| FUNC-HELP-021 | Draft | Should | 1:1 | `llr_12_help.20` | implemented | amended (Track 2 A23 / ADR-0036, design-gate answer A2): the definition-list primitives that render the annotations (Render_Definition_List, Measure_Definition_Width) moved from Help.Layout to the private child Aclida.CLI.Help.List_Layout; behavior unchanged. |

## `02-functional/cli/hooks.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-HOOK-001 | Draft | Should | 1:1 | `llr_3_hooks.1` | implemented |  |
| FUNC-HOOK-002 | Draft | Should | 1:1 | `llr_3_hooks.2` | implemented |  |
| FUNC-HOOK-003 | Draft | Must | split | `llr_3_hooks.3`, `llr_3_hooks.11` | implemented | split: the named hook-point set (an enumeration) and its registration and execution behavior are independent observable aspects.; split: deterministic ordering/composition, per-point short-circuit semantics and introspection APIs are independent observable behaviors; merged (pass-3): the FUNC-HOOK-003 statement on multiple prioritised registrations per point refined by this ordering rule, its stable hook-point enumeration for introspection being the introspection statement of FUNC-HOOK-007. |
| FUNC-HOOK-004 | Draft | Should | split | `llr_3_hooks.4`, `llr_3_hooks.5`, `llr_3_hooks.6` | implemented | split: the result type, the scope-limited data channel and the backward compatibility guarantee are independent observable behaviors. Track 2 A8 (Q11-a, refined): diagnosability wins over R1's "a Short_Circuit prints nothing" — a terminating Short_Circuit always prints a diagnostic, using the hook's context error message when set and a generic point-naming message otherwise; clarified here so .4, .12 and .14 agree.; split: the result type, the scope-limited data channel and the backward compatibility guarantee are independent observable behaviors. |
| FUNC-HOOK-005 | Draft | Could | 1:1 | `llr_3_hooks_backlog.1` | draft |  |
| FUNC-HOOK-006 | Draft | Must | split | `llr_3_hooks.7`, `llr_3_hooks.8`, `llr_3_hooks.9`, `llr_3_hooks.10` | implemented | split: initialization, finalization, ordering/scope and the Run dispatch amendment are independent observable behaviors.; split: initialization, finalization, ordering/scope and the Run dispatch amendment are independent observable behaviors. human decision 2026-11-05, ADR-0042 §3 applied to hooks: the raising On_Finalize hook is caught as llr_3_hooks.18 states; the first failure of the run keeps its exit code. human decision 2026-11-05 (layer 4): the post-handler hooks and the finalizers observe the callback error that a raised handler or middleware records in the run's context; a raising hook keeps its current semantics.; split: initialization, finalization, ordering/scope and the Run dispatch amendment are independent observable behaviors. Track 2 A8 (W2-RF T3): the error-hook context must carry the failing diagnostic, the argv and the resolved command when known — recorded here; the exact metadata key and setters are implementation detail. T3-6c 2026-11-13: a rejecting or raising post-parse hook does not suppress help/version output; first failure wins, human decision. |
| FUNC-HOOK-007 | Draft | Must | split | `llr_3_hooks.11`, `llr_3_hooks.12`, `llr_3_hooks.13` | implemented | split: deterministic ordering/composition, per-point short-circuit semantics and introspection APIs are independent observable behaviors; merged (pass-3): the FUNC-HOOK-003 statement on multiple prioritised registrations per point refined by this ordering rule, its stable hook-point enumeration for introspection being the introspection statement of FUNC-HOOK-007.; split: deterministic ordering/composition, per-point short-circuit semantics and introspection APIs are independent observable behaviors. Track 2 A8 (Q11-c): event and finalizer points keep running every hook and keep the exit code, but a hook Error is no longer dropped — it is reported as a warning naming the point (new bullet above).; split: deterministic ordering/composition, per-point short-circuit semantics and introspection APIs are independent observable behaviors. |

## `02-functional/cli/i18n.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-I18N-001 | Approved | Could | 1:1 | `llr_16_i18n.1` | implemented |  |
| FUNC-I18N-002 | Approved | Could | 1:1 | `llr_16_i18n.2` | implemented |  |
| FUNC-I18N-003 | Approved | Could | 1:1 | `llr_16_i18n.3` | implemented | human 2026-11-24 Q4 (a): an empty translation falls back to the default text for every message; the rule lives in one internal step of Aclida.CLI.I18n.Call_Sites (Consult). Study: workflow/track2-p7e/study.md section B.2 F2b. |
| FUNC-I18N-004 | Approved | Could | 1:1 | `llr_16_i18n.4` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A3): names the opt-in Compose_Identity helper (llr_16_i18n.7) as the one framework substitution, called only by a host callback; the rendering path still expands nothing. |
| FUNC-I18N-005 | Approved | Could | 1:1 | `llr_16_i18n.5` | implemented |  |
| FUNC-I18N-006 | Approved | Must | 1:1 | `llr_16_i18n.6` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answers A1 and A3): the annotation templates of the renderer's translator branch were derived from the active Config fragments (i18n.md §4.4 D4), so the msgid set depended on run-time state; they become the published literals and the extracted catalogue no longer depends on run-time state. |

## `02-functional/cli/parse.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-PARSE-001 | Implemented | Must | 1:1 | `llr_8_parse.1` | implemented |  |
| FUNC-PARSE-002 | Implemented | Must | 1:1 | `llr_8_parse.2` | implemented |  |
| FUNC-PARSE-003 | Implemented | Must | 1:1 | `llr_8_parse.3` | implemented |  |
| FUNC-PARSE-004 | Implemented | Must | split | `llr_8_parse.4`, `llr_8_parse.5` | implemented | split: option kinds and forms are independent of the name-presence precondition; human decision 2026-11-24, P7e-2a: a long name made only of dashes is refused at declaration (click core.py:2924, clap/cobra need a non-empty name after the prefix). The parser path is covered through the factories: Par.Def_Option (aclida-cli-parsing-parser.adb:81) has no check of its own and is fed only from factory-declared Argument records (aclida-cli-commands-root_command.adb:1629-1648, 3727-3742). human decision 2026-11-24, P7e-2a: Set_Name parameter subtype with the declarable-name predicate (Declarable_Name, aclida-cli-arguments.ads). It is a type contract, not a Pre: an explicit exception to Q11, as Q1. The predicate applies to every name Set_Name stores (positional, environment-variable, selector and long option names): a name made only of dashes is refused for all of them, and an empty name stays allowed (short-only options). Holder_Placeholder's leading-dash scan relies on this contract |
| FUNC-PARSE-009 | Implemented | Should | 1:1 | `llr_8_parse.11` | implemented |  |
| FUNC-PARSE-010 | Draft | Should | 1:1 | `llr_8_parse.12` | implemented | W1 triage T6 / A1 (3): an exact long-name match beats the no- negation synthesis at the same visibility level, independently of declaration order |
| FUNC-PARSE-011 | Draft | Should | 1:1 | `llr_8_parse.13` | implemented |  |
| FUNC-PARSE-012 | Implemented | Should | 1:1 | `llr_8_parse.14` | implemented |  |
| FUNC-PARSE-013 | Implemented | Should | 1:1 | `llr_8_parse.15` | implemented | A38 (human, 2026-10-11): --help is global, --version is root-only (declared on the root, not inheritable), matching the code and llr_21_command_ir_json_dump.18/.20; user-declared root global flags are accepted after nested sub-commands; W5-Q1 follow-up A (human decision 2026-10-14, release-prep follow-up): the built-in --help definition is installed per command on every Run, exactly once, so a sub-command declared after an earlier Run is covered; KI-048 P7e D-h (human decision 2026-11-22, llr_1_cmd.58; restated 2026-11-23): the built-in version spelling is no longer recognized at a sub-command level; there it binds to a user declaration visible at that level, inheritance included, and is an unknown option otherwise |
| FUNC-PARSE-014 | Draft | Could | 1:1 | `llr_8_parse.16` | implemented |  |
| FUNC-PARSE-015 | Draft | Should | split | `llr_8_parse.17`, `llr_8_parse.18` | implemented | split: declaration, and splitting/counting are independent mechanisms |
| FUNC-PARSE-005 | Implemented | Must | 1:1 | `llr_8_parse.6` | implemented | ADR-0043 D2 (the context keeps one entry per counted occurrence and the Last_Wins superseded entries are removed, so Get_Option and Get_Option_Chain see the last occurrence), D13 (the accessor result is the private Option_Result), D14 (the Mirror call into the context is a run-time-checked boundary, docs/proof/boundaries.md B-OCC-1) |
| FUNC-PARSE-006 | Implemented | Must | split | `llr_8_parse.7`, `llr_8_parse.8` | implemented | split: sub-command priority and the ``--`` terminator are independent behaviors |
| FUNC-PARSE-007 | Implemented | Must | 1:1 | `llr_8_parse.9` | implemented |  |
| FUNC-PARSE-023 | Draft | Must | split | `llr_8_parse.26`, `llr_8_parse.27`, `llr_8_parse.28` | implemented | split: surplus error, unknown-command exception and permissive/collector handling are independent responses |
| FUNC-PARSE-008 | Implemented | Should | 1:1 | `llr_8_parse.10` | implemented |  |
| FUNC-PARSE-016 | Implemented | Must | 1:1 | `llr_8_parse.19` | implemented |  |
| FUNC-PARSE-017 | Implemented | Must | 1:1 | `llr_8_parse.20` | implemented |  |
| FUNC-PARSE-018 | Implemented | Must | 1:1 | `llr_8_parse.21` | implemented |  |
| FUNC-PARSE-019 | Implemented | Must | 1:1 | `llr_8_parse.22` | implemented |  |
| FUNC-PARSE-020 | Implemented | Should | 1:1 | `llr_8_parse.23` | implemented |  |
| FUNC-PARSE-021 | Implemented | Must | 1:1 | `llr_8_parse.24` | implemented |  |
| FUNC-PARSE-022 | Implemented | Must | 1:1 | `llr_8_parse.25` | implemented |  |
| FUNC-PARSE-024 | Draft | Must | split | `llr_8_parse.29`, `llr_8_parse.30`, `llr_8_parse.31`, `llr_8_parse.32` | implemented | split: per-occurrence semantics, the arity type, capture rules and validation are independent behaviors; split: per-occurrence semantics, the arity type, capture rules and validation are independent behaviors; ADR-0043 D16a: the arity exemption of a bare zero-implicit occurrence |
| FUNC-PARSE-025 | Draft | Must | split | `llr_8_parse.33`, `llr_8_parse.34`, `llr_8_parse.35` | implemented | split: declaration/root default, the three policy semantics and the counting rules are independent behaviors; split: declaration/root default, the three policy semantics and the counting rules are independent behaviors; ADR-0043 D1: the value state of the handle follows the first occurrence under Repeatable and the last under Last_Wins (sentence added in L3) |
| FUNC-PARSE-026 | Draft | Must | split | `llr_8_parse.36`, `llr_8_parse.37`, `llr_8_parse.38` | implemented | split: the declaration precondition, the satisfaction sources, and the diagnostics/derived surfaces are independent behaviors; split: the declaration precondition, the satisfaction sources, and the diagnostics/derived surfaces are independent behaviors; ADR-0043 D16b: a bare occurrence satisfies Required by presence |
| FUNC-PARSE-027 | Draft | Must | split | `llr_8_parse.39`, `llr_8_parse.40`, `llr_8_parse.41` | implemented | split: lexical binding, out-of-scope handling and precedence/level classification are independent behaviors; split: lexical binding, out-of-scope handling and precedence/level classification are independent behaviors; amended KI-048 P7e D-h (human decision 2026-11-22, llr_1_cmd.58; restated 2026-11-23): the built-in version flags are in scope at the root level only |
| FUNC-PARSE-028 | Draft | Must | split | `llr_8_parse.42`, `llr_8_parse.43`, `llr_8_parse.44` | implemented | split: conflicting spellings, declaration capacity and duplicate positionals are three independent registration preconditions; split: conflicting spellings, declaration capacity and duplicate positionals are three independent registration preconditions. human 2026-11-24 P7e-2b: per-command Add_* require a registered command (clap/cobra declare on the sub-command object itself): the existing public precondition of the six Add_* is completed, no new precondition (as Q1); an unregistered owner can then never reach the Command IR dump feed |
| FUNC-PARSE-029 | Draft | Should | split | `llr_8_parse.45`, `llr_8_parse.46`, `llr_8_parse.47` | implemented | split: declaration/attached form, bare occurrence/splitting, and default/env/occurrence interaction are independent behaviors; ADR-0043 D16a: No_Implicit_Values declares no implicit value; split: declaration/attached form, bare occurrence/splitting, and default/env/occurrence interaction are independent behaviors; ADR-0043 D16: an optional-value option with zero implicit values is lot L3b; the bare occurrence blocking the lower sources is stated in llr_20_shell.3 (D12); split: declaration/attached form, bare occurrence/splitting, and default/env/occurrence interaction are independent behaviors; ADR-0043 D12: the default is bound only when no command-line occurrence (bare included) and no environment or provider value is present (sentence added in L3) |
| FUNC-PARSE-030 | Draft | Must | split | `llr_8_parse.48`, `llr_8_parse.49` | implemented | split: the empty-value binding and its counting/validity are independent behaviors |

## `02-functional/cli/shell.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-SHELL-001 | Implemented | Should | 1:1 | `llr_20_shell.30` | implemented |  |
| FUNC-SHELL-004 | Implemented | Should | 1:1 | `llr_20_shell.31` | implemented |  |
| FUNC-SHELL-005 | Implemented | Should | 1:1 | `llr_20_shell.24` | implemented |  |
| FUNC-SHELL-006 | Implemented | Should | 1:1 | `llr_20_shell.35` | implemented |  |
| FUNC-SHELL-007 | Implemented | Should | 1:1 | `llr_20_shell.36` | implemented |  |
| FUNC-SHELL-008 | Implemented | Should | 1:1 | `llr_20_shell.37` | implemented |  |
| FUNC-SHELL-009 | Implemented | Could | split | `llr_20_shell.32`, `llr_20_shell.39`, `llr_20_shell.40`, `llr_20_shell.41`, `llr_20_shell.42`, `llr_20_shell.43`, `llr_20_shell.44`, `llr_20_shell.45`, `llr_20_shell.46`, `llr_20_shell.47`, `llr_20_shell.48`, `llr_20_shell.49` | implemented | split: the interface contract is one behaviour of the extensible backend architecture; the registry, its policies and the integration points are the others (llr_20_shell.39-49). Amended (human decision 2026-11-03: developer-data contracts for shell completion): a function that dispatches carries an implicit Always_Terminates obligation GNATprove cannot discharge, and an abstract function cannot carry a provable bound, so the dispatching derived operations become procedures and the bounded identity primitives and the descriptor arrays become concrete with an empty default.; split: pre-registering the built-in instances is an independent behaviour of the extensible backend architecture; split: the absence of a removal or replacement operation is an independent policy behaviour. A63 (human LLR gate): no removal operation (design Q1); split: the byte-identical built-in guarantee is an independent regression behaviour; split: the per-root registry and its registration result are an independent mechanism; split: the fail-fast collision policy over one case-insensitive namespace is an independent behaviour; split: the registration window relative to the first dispatch is an independent behaviour; split: the registry-derived dynamic listing is an independent behaviour; A85 (human, 2026-10-13): reconciled with llr_20_shell.34 detection (feature review P1); split: the registry-aware selector and its parse-time rejection are an independent mechanism; split: carrying the registry-derived shell names and descriptions into the IR is an independent facet; split: the backend-supplied install path and the unsupported fallback are an independent behaviour; split: the registry-driven detection order is an independent behaviour |
| FUNC-SHELL-010 | Implemented | Should | 1:1 | `llr_20_shell.38` | implemented |  |
| FUNC-SHELL-002 | Approved | Should | 1:1 | `llr_20_shell.1` | implemented |  |
| FUNC-SHELL-002-A | Approved | Must | 1:1 | `llr_20_shell.2` | implemented | ADR-0043 D12: 'no command-line occurrence' includes a bare occurrence (wording change of L3, not a split) |
| FUNC-SHELL-002-B | Approved | Should | merge | `llr_18_env_prefix_binding.4` | implemented | merged: FUNC-SHELL-002-B duplicated the opt-in prefix derivation and the explicit-mapping precedence (its derivation rule and APP_FOO_BAR example are kept here); split: explicit-name precedence and the empty-prefix fall-through are a precedence rule; A2 (human, 2026-11-30, lot 3 sub-lot 3-A): KEEP full Unicode uppercase derivation for env names (straße → STRASSE, as click), specified in llr_18.4 and tested; embedders wanting a portable POSIX name declare it explicitly. |
| FUNC-SHELL-002-C | Approved | Must | 1:1 | `llr_20_shell.3` | implemented | ADR-0043 D12: a bare command-line occurrence blocks the environment, provider and default values (behaviour change of L3, not a split) |
| FUNC-SHELL-002-D | Approved | Must | 1:1 | `llr_20_shell.4` | implemented |  |
| FUNC-SHELL-002-E | Approved | Must | 1:1 | `llr_20_shell.5` | implemented |  |
| FUNC-SHELL-002-F | Approved | Should | 1:1 | `llr_20_shell.6` | implemented |  |
| FUNC-SHELL-002-H | Draft | Must | 1:1 | `llr_20_shell.8` | implemented |  |
| FUNC-SHELL-002-G | Approved | Should | 1:1 | `llr_20_shell.7` | implemented |  |
| FUNC-SHELL-003 | Approved | Should | 1:1 | `llr_20_shell.9` | implemented |  |
| FUNC-SHELL-003-A | Approved | Must | 1:1 | `llr_20_shell.10` | implemented | human decision 2026-11-06: the no-propagation clause of this statement is kept as the provider contract; an exception a provider raises anyway is caught at the dispatch boundary and reported as callback-error during Run (llr_20_shell.54, .55, .57). The public surfaces outside Run keep propagating until their error surface is decided (ADR-0042 layer 7). |
| FUNC-SHELL-003-B | Approved | Must | 1:1 | `llr_20_shell.11` | implemented |  |
| FUNC-SHELL-003-C | Approved | Must | 1:1 | `llr_20_shell.12` | implemented | ADR-0043 D18: a Found answer with no value does not stamp the source (wording change of L3, not a split) |
| FUNC-SHELL-003-D | Approved | Must | 1:1 | `llr_20_shell.13` | implemented |  |
| FUNC-SHELL-003-E | Approved | Must | split | `llr_20_shell.14`, `llr_20_shell.50` | implemented | A80/A82 (human, 2026-10-12): split — the help/log masking clauses moved to llr_20_shell.50 (review-only); the error/diagnostic and sensitive Failed-payload clauses are test-verified; A80/A82 (human, 2026-10-12): split from llr_20_shell.14 — help/log masking is review-only; the diagnostic and sensitive Failed-payload clauses stay test-verified in .14 |
| FUNC-SHELL-003-F | Draft | Must | 1:1 | `llr_20_shell.15` | implemented |  |
| FUNC-SHELL-011 | Approved | Should | 1:1 | `llr_20_shell.16` | implemented |  |
| FUNC-SHELL-011-A | Approved | Should | 1:1 | `llr_20_shell.17` | implemented |  |
| FUNC-SHELL-011-B | Approved | Should | 1:1 | `llr_20_shell.18` | implemented |  |
| FUNC-SHELL-011-C | Approved | Should | 1:1 | `llr_20_shell.19` | implemented |  |
| FUNC-SHELL-011-D | Approved | Should | 1:1 | `llr_20_shell.20` | implemented |  |
| FUNC-SHELL-011-E | Approved | Should | 1:1 | `llr_20_shell.21` | implemented |  |
| FUNC-SHELL-011-F | Approved | Should | 1:1 | `llr_20_shell.22` | implemented | amended (human decision 2026-10-14, W5-Q1): the analogy drops the built-in help subcommand, which exists only on a root that declares at least one sub-command of its own (llr_1_cmd.6). Amended (human decision 2026-11-26, study § 0.1, d085617e): the tree is installed once per root, as cobra's completion installer; a later call replaces only the add/remove provider (last-wins); the provider and the two captured handles are per-root state (P7e-15a, KI-048). |
| FUNC-SHELL-011-G | Approved | Should | 1:1 | `llr_20_shell.23` | implemented | KI-048 P7d-2j, 2026-11-23, human: LLR aligned with the translatable note |
| FUNC-SHELL-012 | Approved | Should | merge | `llr_20_shell.33` | implemented | merged: FUNC-SHELL-013 (Fish candidate format and its golden test) is one acceptance case of the per-backend golden-output rule; priority raised to must to keep FUNC-SHELL-013's |
| FUNC-SHELL-013 | Approved | Must | merge | `llr_20_shell.33` | implemented | merged: FUNC-SHELL-013 (Fish candidate format and its golden test) is one acceptance case of the per-backend golden-output rule; priority raised to must to keep FUNC-SHELL-013's |
| FUNC-SHELL-014 | Draft | Should | merge | `llr_20_shell.28` | implemented | merged: FUNC-SHELL-014 defined the same already-used-option exclusion (its occurrence-policy and inherited-option rules are kept here) |
| FUNC-SHELL-015 | Approved | Should | 1:1 | `llr_20_shell.25` | implemented |  |
| FUNC-SHELL-016 | Approved | Should | 1:1 | `llr_20_shell.34` | implemented | R2c ruling: statement did not describe its implemented detection |
| FUNC-SHELL-017 | Approved | Should | 1:1 | `llr_20_shell.26` | implemented |  |
| FUNC-SHELL-018 | Approved | Should | 1:1 | `llr_20_shell.27` | implemented |  |
| FUNC-SHELL-019 | Approved | Should | merge | `llr_20_shell.28` | implemented | merged: FUNC-SHELL-014 defined the same already-used-option exclusion (its occurrence-policy and inherited-option rules are kept here) |
| FUNC-SHELL-020 | Draft | Should | 1:1 | `llr_20_shell.29` | implemented |  |

## `02-functional/cli/val.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-VAL-001 | Implemented | Must | 1:1 | `llr_9_val.1` | implemented |  |
| FUNC-VAL-002 | Implemented | Should | 1:1 | `llr_9_val.2` | implemented |  |
| FUNC-VAL-006 | Implemented | Should | 1:1 | `llr_9_val.7` | implemented | KI-046 H, 2026-11-18: pattern '?' matches one code point |
| FUNC-VAL-007 | Implemented | Should | split | `llr_9_val.8`, `llr_9_val.9` | implemented | split: applying a default and displaying it in help are independent behaviors |
| FUNC-VAL-003 | Draft | Must | split | `llr_9_val.3`, `llr_9_val.4` | implemented | split: the relationship kinds and the presence semantics are independent behaviors; split: the presence definition and its examples are independent of the relationship-kind list; D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md) |
| FUNC-VAL-004 | Draft | Should | 1:1 | `llr_9_val.5` | approved | amended (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): the fixed upper bound 3 and the implicit count 3 become the root's Suggestion_Policy (defaults unchanged); verification promoted to test (Test_Suggestion_Policy_Distance_Reaches_Report, Test_Suggestion_Policy_Count_Reaches_Report). Clarified 2026-11-03 (human decision: in-house Damerau-Levenshtein replaces the distance crate): the distance is optimal string alignment; the word Levenshtein is corrected, the output is unchanged for in-cap inputs. |
| FUNC-VAL-005 | Implemented | Must | 1:1 | `llr_9_val.6` | implemented |  |
| FUNC-VAL-008 | Implemented | Must | 1:1 | `llr_9_val.10` | implemented |  |
| FUNC-VAL-009 | Implemented | Must | 1:1 | `llr_9_val.11` | implemented |  |
| FUNC-VAL-010 | Implemented | Must | 1:1 | `llr_9_val.12` | implemented |  |
| FUNC-VAL-011 | Implemented | Must | 1:1 | `llr_9_val.13` | implemented |  |
| FUNC-VAL-012 | Implemented | Should | 1:1 | `llr_9_val.14` | implemented |  |
| FUNC-VAL-013 | Implemented | Should | 1:1 | `llr_9_val.15` | implemented |  |
| FUNC-VAL-014 | Implemented | Should | 1:1 | `llr_9_val.16` | implemented | amended: Track 2 A14 (Q14 / RRJ-F3) — the severity list and the fluent API name the three framework levels, including ``fatal`` and ``As_Fatal`` (Track 2 A8). |
| FUNC-VAL-015 | Implemented | Must | 1:1 | `llr_9_val.17` | implemented | D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md): a short-circuited or unknown operand names nothing.  amended: Track 2 A7 (Q7 / C3) — the statement said "short-circuiting on the first error"; ADR-0030 (lines 90-91, "Validation collects every error") and the implementation collect every failing rule and render them together.  amended again: Track 2 A8 (Q8) — validation collects by default but stops at the first blocking failure, a rule declared fatal or one the framework cannot evaluate soundly because a referenced value is unusable (a conversion failure); the failures collected so far are reported with the blocking one, and a declared fatal severity plus the As_Fatal builder implement it.  amended again: Track 2 A14 (Q14) — the framework classification is exact: a failure is blocking only when a value-dependent leaf actually evaluated on the failing path read a conversion-failed argument (an Unknown three-valued outcome); a short-circuited branch and a presence-only relationship do not stop evaluation. |
| FUNC-VAL-016 | Draft | Should | split | `llr_9_val.18`, `llr_9_val.19`, `llr_9_val.20`, `llr_9_val.21` | implemented | split: the accepted syntax, the source coverage, the conversion/rejection rule and the decimal rendering surfaces are independent behaviors |
| FUNC-VAL-017 | Draft | Must | split | `llr_9_val.22`, `llr_9_val.23`, `llr_9_val.24`, `llr_9_val.25`, `llr_9_val.26` | implemented | merged: FUNC-ENV-012 (typed-rule part: environment entities as constraint members) is a refinement of this declaration rule, re-scoped from 'registered on the Root_Command' to command-scoped (ADR-0034); the FUNC-ENV-012 Group_ID part (Set_Group_ID mutual-exclusion groups) is dropped without a disposition because FUNC-ENV-012 lives on here and Group_ID has no enforced semantics (ADR-0033 §11); split: scope/declaration, evaluation, the unchanged root call, the declaration precondition and the read-only queries are independent behaviors; split: scope/declaration, evaluation, the unchanged root call, the declaration precondition and the read-only queries are independent behaviors |

## `02-functional/cli/validation-callback-arg-ref.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-VCAR-001 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.1` | implemented |  |
| FUNC-VCAR-002 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.2` | implemented |  |
| FUNC-VCAR-003 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.3` | implemented |  |
| FUNC-VCAR-004 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.4` | implemented |  |
| FUNC-VCAR-005 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.5` | implemented |  |
| FUNC-VCAR-006 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.6` | implemented |  |
| FUNC-VCAR-007 | Approved | Must | 1:1 | `llr_5_validation_callback_arg_ref.7` | implemented |  |

## `02-functional/reflow/ansi.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-040 | Approved | Must | 1:1 | `llr_36_reflow_ansi.1` | implemented |  |
| FUNC-REFLOW-041 | Approved | Must | 1:1 | `llr_36_reflow_ansi.2` | implemented |  |
| FUNC-REFLOW-042 | Approved | Must | 1:1 | `llr_36_reflow_ansi.3` | implemented |  |
| FUNC-REFLOW-043 | Approved | Must | 1:1 | `llr_36_reflow_ansi.4` | implemented |  |
| FUNC-REFLOW-044 | Approved | Must | 1:1 | `llr_36_reflow_ansi.5` | implemented |  |
| FUNC-REFLOW-045 | Approved | Must | 1:1 | `llr_36_reflow_ansi.6` | implemented |  |
| FUNC-REFLOW-046 | Approved | Must | 1:1 | `llr_36_reflow_ansi.7` | implemented |  |

## `02-functional/reflow/fill.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-020 | Approved | Should | 1:1 | `llr_33_reflow_fill.1` | implemented |  |
| FUNC-REFLOW-021 | Approved | Should | 1:1 | `llr_33_reflow_fill.2` | implemented |  |
| FUNC-REFLOW-022 | Approved | Should | 1:1 | `llr_33_reflow_fill.3` | implemented |  |
| FUNC-REFLOW-023 | Approved | Should | 1:1 | `llr_33_reflow_fill.4` | implemented |  |
| FUNC-REFLOW-024 | Approved | Should | 1:1 | `llr_33_reflow_fill.5` | implemented |  |

## `02-functional/reflow/indent_dedent.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-025 | Approved | Must | 1:1 | `llr_34_reflow_indent_dedent.1` | implemented |  |
| FUNC-REFLOW-026 | Approved | Must | retired | llr_34_reflow_indent_dedent.1 | — | Rejected (Q-R1): the unconditional all-lines Indent policy is dropped in favour of the shipped Python-compatible policy, which prefixes only non-empty lines and leaves empty and whitespace-only lines unprefixed; see llr_34_reflow_indent_dedent.1 and Aclida.Reflow.Indent. |
| FUNC-REFLOW-027 | Approved | Must | 1:1 | `llr_34_reflow_indent_dedent.2` | implemented |  |
| FUNC-REFLOW-028 | Approved | Must | 1:1 | `llr_34_reflow_indent_dedent.3` | implemented |  |
| FUNC-REFLOW-029 | Approved | Must | 1:1 | `llr_34_reflow_indent_dedent.4` | implemented |  |

## `02-functional/reflow/options.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-005 | Approved | Must | 1:1 | `llr_31_reflow_options.1` | implemented |  |
| FUNC-REFLOW-006 | Approved | Must | 1:1 | `llr_31_reflow_options.2` | implemented |  |
| FUNC-REFLOW-007 | Approved | Must | 1:1 | `llr_31_reflow_options.3` | implemented |  |
| FUNC-REFLOW-008 | Approved | Must | 1:1 | `llr_31_reflow_options.4` | implemented |  |
| FUNC-REFLOW-009 | Approved | Should | 1:1 | `llr_31_reflow_options.5` | implemented |  |

## `02-functional/reflow/tabs.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-060 | Approved | Must | 1:1 | `llr_38_reflow_tabs.1` | implemented |  |
| FUNC-REFLOW-061 | Approved | Must | 1:1 | `llr_38_reflow_tabs.2` | implemented |  |
| FUNC-REFLOW-062 | Approved | Must | 1:1 | `llr_38_reflow_tabs.3` | implemented |  |

## `02-functional/reflow/truncate.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-030 | Approved | Must | 1:1 | `llr_35_reflow_truncate.1` | implemented |  |
| FUNC-REFLOW-031 | Approved | Must | 1:1 | `llr_35_reflow_truncate.2` | implemented |  |
| FUNC-REFLOW-032 | Approved | Must | 1:1 | `llr_35_reflow_truncate.3` | implemented |  |
| FUNC-REFLOW-033 | Approved | Must | 1:1 | `llr_35_reflow_truncate.4` | implemented |  |
| FUNC-REFLOW-034 | Approved | Must | 1:1 | `llr_35_reflow_truncate.5` | implemented |  |

## `02-functional/reflow/width.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-050 | Approved | Must | 1:1 | `llr_37_reflow_width.1` | implemented |  |
| FUNC-REFLOW-051 | Approved | Could | 1:1 | `llr_37_reflow_width.2` | implemented |  |
| FUNC-REFLOW-052 | Approved | Should | 1:1 | `llr_37_reflow_width.3` | implemented |  |
| FUNC-REFLOW-053 | Approved | Must | 1:1 | `llr_37_reflow_width.4` | implemented |  |
| FUNC-REFLOW-054 | Approved | Should | 1:1 | `llr_37_reflow_width.5` | implemented |  |

## `02-functional/reflow/wrap.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-REFLOW-010 | Approved | Must | 1:1 | `llr_32_reflow_wrap.1` | implemented |  |
| FUNC-REFLOW-011 | Approved | Must | 1:1 | `llr_32_reflow_wrap.2` | implemented |  |
| FUNC-REFLOW-012 | Approved | Must | 1:1 | `llr_32_reflow_wrap.3` | implemented |  |
| FUNC-REFLOW-013 | Approved | Must | 1:1 | `llr_32_reflow_wrap.4` | implemented |  |
| FUNC-REFLOW-014 | Approved | Must | 1:1 | `llr_32_reflow_wrap.5` | implemented |  |
| FUNC-REFLOW-015 | Approved | Should | 1:1 | `llr_32_reflow_wrap.6` | implemented |  |
| FUNC-REFLOW-016 | Approved | Must | 1:1 | `llr_32_reflow_wrap.7` | implemented |  |
| FUNC-REFLOW-017 | Approved | Must | 1:1 | `llr_32_reflow_wrap.8` | implemented |  |

## `02-functional/style/adaptive.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-060 | Approved | Must | 1:1 | `llr_30_style_adaptive.1` | implemented |  |
| FUNC-STYLE-061 | Approved | Must | 1:1 | `llr_30_style_adaptive.2` | implemented |  |
| FUNC-STYLE-062 | Approved | Must | 1:1 | `llr_30_style_adaptive.3` | implemented |  |
| FUNC-STYLE-063 | Approved | Should | 1:1 | `llr_30_style_adaptive.4` | implemented |  |
| FUNC-STYLE-064 | Approved | Must | 1:1 | `llr_30_style_adaptive.5` | implemented |  |
| FUNC-STYLE-080 | Approved | Must | 1:1 | `llr_30_style_adaptive.6` | implemented |  |
| FUNC-STYLE-081 | Approved | Must | 1:1 | `llr_30_style_adaptive.7` | implemented |  |
| FUNC-STYLE-082 | Approved | Must | 1:1 | `llr_30_style_adaptive.8` | implemented |  |
| FUNC-STYLE-083 | Approved | Must | 1:1 | `llr_30_style_adaptive.9` | implemented |  |
| FUNC-STYLE-084 | Approved | Must | 1:1 | `llr_30_style_adaptive.10` | implemented |  |
| FUNC-STYLE-085 | Approved | Must | 1:1 | `llr_30_style_adaptive.11` | implemented |  |
| FUNC-STYLE-086 | Approved | Must | 1:1 | `llr_30_style_adaptive.12` | implemented |  |
| FUNC-STYLE-087 | Approved | Must | 1:1 | `llr_30_style_adaptive.13` | implemented |  |
| FUNC-STYLE-088 | Approved | Must | 1:1 | `llr_30_style_adaptive.14` | implemented |  |
| FUNC-STYLE-089 | Approved | Must | 1:1 | `llr_30_style_adaptive.15` | implemented |  |
| FUNC-STYLE-089B | Approved | Must | 1:1 | `llr_30_style_adaptive.16` | implemented |  |
| FUNC-STYLE-091 | Approved | Must | 1:1 | `llr_30_style_adaptive.17` | implemented |  |

## `02-functional/style/ansi.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-040 | Approved | Must | 1:1 | `llr_28_style_ansi.1` | implemented |  |
| FUNC-STYLE-041 | Approved | Must | 1:1 | `llr_28_style_ansi.2` | implemented |  |
| FUNC-STYLE-042 | Approved | Must | 1:1 | `llr_28_style_ansi.3` | implemented |  |
| FUNC-STYLE-043 | Approved | Must | 1:1 | `llr_28_style_ansi.4` | implemented |  |
| FUNC-STYLE-044 | Approved | Must | 1:1 | `llr_28_style_ansi.5` | implemented |  |
| FUNC-STYLE-045 | Approved | Must | 1:1 | `llr_28_style_ansi.6` | implemented |  |
| FUNC-STYLE-046 | Approved | Must | 1:1 | `llr_28_style_ansi.7` | implemented |  |

## `02-functional/style/color.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-005 | Approved | Could | 1:1 | `llr_24_style_color.1` | implemented |  |
| FUNC-STYLE-006 | Approved | Could | 1:1 | `llr_24_style_color.2` | implemented |  |
| FUNC-STYLE-007 | Approved | Must | 1:1 | `llr_24_style_color.3` | implemented |  |
| FUNC-STYLE-070 | Approved | Must | 1:1 | `llr_24_style_color.4` | implemented |  |
| FUNC-STYLE-071 | Approved | Must | 1:1 | `llr_24_style_color.5` | implemented |  |
| FUNC-STYLE-072 | Approved | Must | 1:1 | `llr_24_style_color.6` | implemented |  |
| FUNC-STYLE-073 | Approved | Must | 1:1 | `llr_24_style_color.7` | implemented |  |
| FUNC-STYLE-074 | Approved | Must | 1:1 | `llr_24_style_color.8` | implemented |  |
| FUNC-STYLE-075 | Approved | Must | 1:1 | `llr_24_style_color.9` | implemented |  |
| FUNC-STYLE-076 | Approved | Must | 1:1 | `llr_24_style_color.10` | implemented |  |
| FUNC-STYLE-077 | Approved | Must | 1:1 | `llr_24_style_color.11` | implemented |  |
| FUNC-STYLE-078 | Approved | Must | 1:1 | `llr_24_style_color.12` | implemented |  |
| FUNC-STYLE-079 | Approved | Must | 1:1 | `llr_24_style_color.13` | implemented |  |

## `02-functional/style/hyperlink.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-030 | Approved | Must | 1:1 | `llr_27_style_hyperlink.1` | implemented |  |
| FUNC-STYLE-031 | Approved | Must | 1:1 | `llr_27_style_hyperlink.2` | implemented |  |
| FUNC-STYLE-032 | Approved | Must | 1:1 | `llr_27_style_hyperlink.3` | implemented | CONOPS 5.1 destination-plus-detection gate plus active confirmation: Hyperlink_Capabilities issues one bounded XTVERSION query (100 ms) per TTY stream per run only when the passive support is Likely_Supported, then Refine_For_Destination promotes/demotes through Refine_With_XTVERSION; the per-stream cache is an atomic Reserve/Wait/Publish protocol with no public test seam, and Get_Full/Detect_Full are not called (Track 2 A1 (3), A3, W1-RE2, W1-RE3) |
| FUNC-STYLE-033 | Approved | Must | 1:1 | `llr_27_style_hyperlink.4` | implemented |  |
| FUNC-STYLE-034 | Approved | Must | 1:1 | `llr_27_style_hyperlink.5` | implemented |  |
| FUNC-STYLE-035 | Approved | Must | 1:1 | `llr_27_style_hyperlink.6` | implemented |  |
| FUNC-STYLE-036 | Approved | Must | 1:1 | `llr_27_style_hyperlink.7` | implemented |  |
| FUNC-STYLE-037 | Approved | Should | 1:1 | `llr_27_style_hyperlink.8` | implemented |  |

## `02-functional/style/render.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-020 | Approved | Must | 1:1 | `llr_26_style_render.1` | implemented |  |
| FUNC-STYLE-021 | Approved | Must | 1:1 | `llr_26_style_render.2` | implemented |  |
| FUNC-STYLE-022 | Approved | Must | 1:1 | `llr_26_style_render.3` | implemented |  |
| FUNC-STYLE-028 | Approved | Must | 1:1 | `llr_26_style_render.9` | implemented |  |
| FUNC-STYLE-023 | Approved | Must | 1:1 | `llr_26_style_render.4` | implemented |  |
| FUNC-STYLE-024 | Approved | Must | 1:1 | `llr_26_style_render.5` | implemented |  |
| FUNC-STYLE-025 | Approved | Must | 1:1 | `llr_26_style_render.6` | implemented |  |
| FUNC-STYLE-026 | Approved | Must | 1:1 | `llr_26_style_render.7` | implemented |  |
| FUNC-STYLE-027 | Approved | Must | 1:1 | `llr_26_style_render.8` | implemented |  |

## `02-functional/style/style.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-010 | Approved | Must | 1:1 | `llr_25_style_style.1` | implemented |  |
| FUNC-STYLE-011 | Approved | Must | 1:1 | `llr_25_style_style.2` | implemented |  |
| FUNC-STYLE-012 | Approved | Must | 1:1 | `llr_25_style_style.3` | implemented |  |
| FUNC-STYLE-013 | Approved | Must | 1:1 | `llr_25_style_style.4` | implemented |  |
| FUNC-STYLE-015 | Approved | Must | 1:1 | `llr_25_style_style.5` | implemented |  |
| FUNC-STYLE-016 | Approved | Must | 1:1 | `llr_25_style_style.6` | implemented |  |

## `02-functional/style/width.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-STYLE-050 | Approved | Must | 1:1 | `llr_29_style_width.1` | implemented |  |
| FUNC-STYLE-051 | Approved | Must | 1:1 | `llr_29_style_width.2` | implemented |  |
| FUNC-STYLE-052 | Approved | Must | 1:1 | `llr_29_style_width.3` | implemented |  |

## `03-non-functional.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| NFR-PERF-001 | Approved | Must | 1:1 | `llr_39_nfr_backlog.1` | approved |  |
| NFR-PERF-002 | Approved | Must | 1:1 | `llr_39_nfr_backlog.2` | approved |  |
| NFR-PERF-003 | Approved | Should | 1:1 | `llr_39_nfr_backlog.3` | approved |  |
| NFR-COMPAT-001 | Approved | Must | 1:1 | `llr_39_nfr.1` | implemented |  |
| NFR-COMPAT-002 | Approved | Must | 1:1 | `llr_39_nfr.5` | implemented | amended: the legacy Ada 2012 floor was never enforced; the code uses Ada 2022 bracket aggregates and the String_Literal aspect (workflow/track1-docs-cleanup/pass1-reqs.md § NFR-COMPAT-002, Draft A approved by A1 Q-R0); the duplicated no-compiler-specific-package clause dropped in favor of llr_39_nfr.1 (A3 e). Human decision 2026-10-27, toolchain alignment: GNAT 15.1.2 is the validated library compiler for the whole family, the GNAT 15 floor is kept, and the machine-wide toolchain selection stays on 15.1.2. Human decision 2026-12-01 (lot gnat16-toolchain): the floor moves to GNAT 16 (gnatprove and sparklib ^16.1.0); the validated library compiler is GNAT 16.1.0; the GNAT 15 floor is withdrawn; the machine-wide selection stays on 15.2.1 (the tool crates keep their own pins, see tools/toolchain.expected) |
| NFR-COMPAT-003 | Approved | Must | 1:1 | `llr_39_nfr_backlog.4` | approved |  |
| NFR-COMPAT-004 | Approved | Should | retired | Q-R6 (workflow/track1-docs-cleanup/questions.md A1) | — | "Optimized for embedded systems with limited resources" has no measurable target, no embedded build profile and no oracle. A measurable embedded target (for example a binary-size budget) may reintroduce it after the first public release. |
| NFR-DEP-001 | Approved | Must | 1:1 | `llr_39_nfr.2` | implemented |  |
| NFR-DEP-002 | Approved | Should | 1:1 | `llr_39_nfr.6` | implemented |  |
| NFR-DEP-003 | Approved | Could | retired | Q-R7 (workflow/track1-docs-cleanup/questions.md A1) | — | Moot: no crate depends on readline or ncurses (no such dependency in any libs/*/alire.toml or libs/*/src), so keeping that support optional and isolated constrains nothing. |
| NFR-QUAL-001 | Approved | Must | 1:1 | `llr_39_nfr_backlog.5` | approved |  |
| NFR-QUAL-002 | Approved | Must | 1:1 | `llr_39_nfr_backlog.6` | approved |  |
| NFR-QUAL-003 | Approved | Must | retired | Q-R8 (workflow/track1-docs-cleanup/questions.md A1) | — | "Zero CVEs in the first year" is not a property of the software and admits no oracle; the security posture rests on the absence of run-time errors of CONOPS §7.1 and the SPARK ladder (ADR-0003). |
| NFR-QUAL-004 | Approved | Should | 1:1 | `llr_39_nfr_backlog.7` | approved |  |
| NFR-SPARK-001 | Draft | Should | 1:1 | `llr_39_nfr_backlog.8` | draft |  |
| NFR-SPARK-002 | Draft | Could | 1:1 | `llr_39_nfr_backlog.9` | draft |  |
| NFR-ARCH-001 | Approved | Must | 1:1 | `llr_39_nfr.3` | implemented |  |
| NFR-ARCH-002 | Approved | Must | 1:1 | `llr_39_nfr_backlog.10` | approved |  |
| NFR-ARCH-003 | Approved | Should | retired | ADR-0002 (retired 2026-10-06) | — | Retired (Q-R10): the functional/simple interface beside the object-oriented one was the ADR-0002 applicative-parser idea, retired on 2026-10-06 and never implemented; the framework offers the one declaration API. |
| NFR-ARCH-004 | Approved | Should | 1:1 | `llr_39_nfr.4` | implemented |  |

## `man-pages.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-MAN-001 | Approved | Must | 1:1 | `llr_22_man_pages.1` | implemented |  |
| FUNC-MAN-002 | Approved | Must | 1:1 | `llr_22_man_pages.2` | implemented |  |
| FUNC-MAN-003 | Approved | Must | merge | `llr_22_man_pages.3` | implemented | merged: the FUNC-MKDN-003 no-runtime-exposure statement duplicated the no-runtime-flag and no-entry-point rule for Markdown; FUNC-MKDN-003 split: its distribution shape and one-binary selector stay in the Markdown document |
| FUNC-MAN-004 | Approved | Must | 1:1 | `llr_22_man_pages.4` | implemented |  |
| FUNC-MAN-005 | Approved | Must | 1:1 | `llr_22_man_pages.5` | implemented |  |
| FUNC-MAN-006 | Approved | Must | 1:1 | `llr_22_man_pages.6` | implemented |  |
| FUNC-MAN-007 | Approved | Must | 1:1 | `llr_22_man_pages.7` | implemented |  |
| FUNC-MAN-008 | Approved | Must | 1:1 | `llr_22_man_pages.8` | implemented |  |
| FUNC-MAN-009 | Approved | Must | 1:1 | `llr_22_man_pages.9` | implemented |  |
| FUNC-MAN-010 | Approved | Must | 1:1 | `llr_22_man_pages.10` | implemented |  |
| FUNC-MAN-011 | Approved | Must | merge | `llr_22_man_pages.11` | implemented | merged: FUNC-MAN-021 duplicated the configurable filename separator with its hyphen default |
| FUNC-MAN-012 | Approved | Must | 1:1 | `llr_22_man_pages.12` | implemented |  |
| FUNC-MAN-013 | Approved | Must | 1:1 | `llr_22_man_pages.13` | implemented |  |
| FUNC-MAN-014 | Approved | Must | 1:1 | `llr_22_man_pages.14` | implemented |  |
| FUNC-MAN-015 | Approved | Must | merge | `llr_23_markdown_docs.34` | implemented | merged: FUNC-MAN-015 duplicated the byte-identical output contract for manual pages; split: the byte-identical contract and the no-run-dependent-values rule are independent behaviors |
| FUNC-MAN-025 | Approved | Must | 1:1 | `llr_22_man_pages.22` | implemented |  |
| REQ-MAN-001 | Approved | Must | 1:1 | `llr_22_man_pages.24` | implemented |  |
| REQ-MAN-002 | Approved | Must | merge | `llr_23_markdown_docs.39` | implemented | merged: REQ-MAN-002 duplicated the Aclida.CLI-free data path with a CLI-authored command-line surface; split: the shared schema core, the additive renderer dispatch and the decoupling rule are independent obligations |
| REQ-MAN-003 | Approved | Must | 1:1 | `llr_22_man_pages.25` | implemented |  |
| REQ-MAN-004 | Approved | Must | split | `llr_22_man_pages.26`, `llr_23_markdown_docs.45` | implemented | split: REQ-MAN-004's pure-ASCII ROFF encoding stays here, its single backend-independent golden set is stated format-neutrally with REQ-MKDN-005; split: REQ-MAN-004's single backend-independent golden set is stated format-neutrally here, its pure-ASCII ROFF encoding stays in the manual-page document; split: the backend-independent golden set and the single-backend build exemption are independent obligations |
| REQ-MAN-005 | Approved | Should | split | `llr_23_markdown_docs.42`, `llr_23_markdown_docs.43` | implemented | merged: REQ-MAN-005 duplicated the checker-when-available rule for manual pages (its groff check lands here, its absence semantics in the absence statement); split: the lint check and its absence semantics are independent obligations; merged: REQ-MAN-005 duplicated the checker-when-available rule for manual pages (its absence semantics land here, its groff check in the check statement); split: the lint check and its absence semantics are independent obligations |
| REQ-MAN-006 | Approved | Must | split | `llr_23_markdown_docs.40`, `llr_23_markdown_docs.41` | implemented | merged: REQ-MAN-006 duplicated the real-producer fixture rule and the golden coverage list for manual pages (its fixture rule lands here, its golden list with the escaping and determinism tests in the golden statement); split: the real-producer fixture source and the golden coverage list are independent obligations; merged: REQ-MAN-006 duplicated the real-producer fixture rule and the golden coverage list for manual pages (its golden list with the escaping and determinism tests lands here, its fixture rule in the fixture statement); split: the real-producer fixture source and the golden coverage list are independent obligations |
| REQ-MAN-007 | Approved | Must | 1:1 | `llr_22_man_pages.27` | implemented |  |
| REQ-MAN-008 | Approved | Should | 1:1 | `llr_22_man_pages.28` | implemented |  |
| REQ-MAN-009 | Draft | Must | 1:1 | `llr_22_man_pages.29` | implemented |  |
| REQ-MAN-010 | Draft | Should | 1:1 | `llr_22_man_pages.30` | implemented |  |
| REQ-MAN-011 | Draft | Should | 1:1 | `llr_22_man_pages.31` | implemented |  |
| REQ-MAN-012 | Draft | Should | split | `llr_22_man_pages.32`, `llr_22_man_pages.33`, `llr_22_man_pages.34` | implemented | split: strict-reader acceptance with section placement, in-scope and hidden resolution, and entry layout with English reading are independent behaviors; split: strict-reader acceptance with section placement, in-scope and hidden resolution, and entry layout with English reading are independent behaviors; amended: Track 2 A14 (Q14 / RRJ-F3) — the severity marker covers the fatal level next to warning; amended: Track 2 A18 (Q18 / RRJ2-F1) — the text pattern names the (fatal) marker |
| REQ-MAN-013 | Draft | Should | split | `llr_22_man_pages.35`, `llr_22_man_pages.36` | implemented | split: strict-reader acceptance of the typed-value facets and their rendering are independent behaviors |
| REQ-MAN-014 | Draft | Should | split | `llr_22_man_pages.37`, `llr_22_man_pages.38` | implemented | split: positional entry rendering and standalone environment entry rendering are independent behaviors |
| REQ-MAN-015 | Draft | Should | split | `llr_22_man_pages.39`, `llr_22_man_pages.40` | implemented | split: strict-reader acceptance with value precedence and the root-page sections are independent behaviors |
| REQ-MAN-016 | Draft | Must | 1:1 | `llr_22_man_pages.41` | implemented |  |
| REQ-MAN-017 | Implemented | Should | 1:1 | `llr_22_man_pages.42` | implemented |  |
| FUNC-MAN-016 | Approved | Should | 1:1 | `llr_22_man_pages.15` | implemented |  |
| FUNC-MAN-017 | Approved | Should | 1:1 | `llr_22_man_pages.16` | implemented |  |
| FUNC-MAN-018 | Approved | Should | 1:1 | `llr_22_man_pages.17` | implemented |  |
| FUNC-MAN-019 | Approved | Should | 1:1 | `llr_22_man_pages.18` | implemented |  |
| FUNC-MAN-020 | Approved | Should | 1:1 | `llr_22_man_pages.19` | implemented |  |
| FUNC-MAN-026 | Approved | Should | 1:1 | `llr_22_man_pages.23` | implemented |  |
| FUNC-MAN-021 | Approved | Could | merge | `llr_22_man_pages.11` | implemented | merged: FUNC-MAN-021 duplicated the configurable filename separator with its hyphen default |
| FUNC-MAN-022 | Approved | Could | 1:1 | `llr_22_man_pages_backlog.1` | approved |  |
| FUNC-MAN-023 | Approved | Could | split | `llr_22_man_pages.20`, `llr_22_man_pages_backlog.2` | approved, implemented | split: caller-controlled section suppression is implemented while caller-controlled reordering is deferred |
| FUNC-MAN-024 | Approved | Could | 1:1 | `llr_22_man_pages.21` | implemented |  |
| FUNC-MAN-027 | Approved | Could | 1:1 | `llr_22_man_pages_backlog.3` | approved |  |

## `markdown-docs.sdoc`

| Legacy UID | Legacy status | Priority | Disposition | Target(s) | New status | Decision |
|---|---|---|---|---|---|---|
| FUNC-MKDN-001 | Approved | Must | split | `llr_23_markdown_docs.1`, `llr_23_markdown_docs.2` | implemented | split: the dump-derived input seam and the no-parallel-metadata rule are independent constraints |
| FUNC-MKDN-002 | Approved | Must | split | `llr_23_markdown_docs.3`, `llr_23_markdown_docs.4` | implemented | split: the output dialect and its static-site consumability are independent promises |
| FUNC-MKDN-003 | Approved | Must | split | `llr_22_man_pages.3`, `llr_23_markdown_docs.5`, `llr_23_markdown_docs.6` | implemented | merged: the FUNC-MKDN-003 no-runtime-exposure statement duplicated the no-runtime-flag and no-entry-point rule for Markdown; FUNC-MKDN-003 split: its distribution shape and one-binary selector stay in the Markdown document; split: the distribution shape, the one-binary selector and the no-runtime-exposure rule are independent properties; reworded (Track 1 pass-4): the standalone-tool clause, stated by llr_22_man_pages.3 since the pass-3 merge, is cross-referenced instead of repeated; split: the distribution shape, the one-binary selector and the no-runtime-exposure rule are independent properties |
| FUNC-MKDN-004 | Approved | Must | split | `llr_23_markdown_docs.7`, `llr_23_markdown_docs.8` | implemented | split: the coverage rule and the hidden-command exclusion are independent behaviors |
| FUNC-MKDN-005 | Approved | Must | split | `llr_23_markdown_docs.9`, `llr_23_markdown_docs.10` | implemented | split: the header content and the no-fabrication rule are independent behaviors |
| FUNC-MKDN-006 | Approved | Must | split | `llr_23_markdown_docs.11`, `llr_23_markdown_docs.12` | implemented | split: the mandatory subsection and the composition of the usage line are independent behaviors |
| FUNC-MKDN-007 | Approved | Must | split | `llr_23_markdown_docs.13`, `llr_23_markdown_docs.14` | implemented | split: the section content and its conditional omission are independent behaviors |
| FUNC-MKDN-008 | Draft | Must | split | `llr_23_markdown_docs.15`, `llr_23_markdown_docs.16`, `llr_23_markdown_docs.17`, `llr_23_markdown_docs.18` | implemented | split: the section content, the repeatable policy, the other occurrence policies and the negation spelling are independent behaviors |
| FUNC-MKDN-016 | Approved | Must | split | `llr_23_markdown_docs.30`, `llr_23_markdown_docs.31` | implemented | split: the escaping rules and the no-truncation rule are independent behaviors |
| FUNC-MKDN-017 | Approved | Must | split | `llr_23_markdown_docs.32`, `llr_23_markdown_docs.33` | implemented | split: the lossless rendering and the dump-escape decoding are independent behaviors |
| FUNC-MKDN-018 | Approved | Must | split | `llr_23_markdown_docs.34`, `llr_23_markdown_docs.35` | implemented | merged: FUNC-MAN-015 duplicated the byte-identical output contract for manual pages; split: the byte-identical contract and the no-run-dependent-values rule are independent behaviors; split: the byte-identical contract and the no-run-dependent-values rule are independent behaviors |
| FUNC-MKDN-019 | Approved | Must | 1:1 | `llr_23_markdown_docs.36` | implemented |  |
| FUNC-MKDN-009 | Approved | Should | 1:1 | `llr_23_markdown_docs.19` | implemented |  |
| FUNC-MKDN-010 | Approved | Should | 1:1 | `llr_23_markdown_docs.20` | implemented |  |
| FUNC-MKDN-011 | Approved | Should | 1:1 | `llr_23_markdown_docs.21` | implemented |  |
| FUNC-MKDN-012 | Approved | Should | split | `llr_23_markdown_docs.22`, `llr_23_markdown_docs.23`, `llr_23_markdown_docs.24` | implemented | split: the section presence, the standalone scope selection and the name-fidelity rule are independent behaviors |
| FUNC-MKDN-013 | Approved | Should | 1:1 | `llr_23_markdown_docs.25` | implemented |  |
| FUNC-MKDN-014 | Approved | Should | split | `llr_23_markdown_docs.26`, `llr_23_markdown_docs.27` | implemented | split: the generated cross-links and the no-invented-references rule are independent behaviors |
| FUNC-MKDN-015 | Approved | Should | split | `llr_23_markdown_docs.28`, `llr_23_markdown_docs.29` | implemented | split: the distinct inherited representation and the dump-derived selection are independent behaviors |
| FUNC-MKDN-020 | Draft | Should | 1:1 | `llr_23_markdown_docs.65` | implemented |  |
| REQ-MKDN-001 | Approved | Must | split | `llr_23_markdown_docs.37`, `llr_23_markdown_docs.38`, `llr_23_markdown_docs.39` | implemented | split: the shared schema core, the additive renderer dispatch and the decoupling rule are independent obligations; merged: REQ-MAN-002 duplicated the Aclida.CLI-free data path with a CLI-authored command-line surface; split: the shared schema core, the additive renderer dispatch and the decoupling rule are independent obligations |
| REQ-MKDN-002 | Approved | Must | split | `llr_23_markdown_docs.40`, `llr_23_markdown_docs.41` | implemented | merged: REQ-MAN-006 duplicated the real-producer fixture rule and the golden coverage list for manual pages (its fixture rule lands here, its golden list with the escaping and determinism tests in the golden statement); split: the real-producer fixture source and the golden coverage list are independent obligations; merged: REQ-MAN-006 duplicated the real-producer fixture rule and the golden coverage list for manual pages (its golden list with the escaping and determinism tests lands here, its fixture rule in the fixture statement); split: the real-producer fixture source and the golden coverage list are independent obligations |
| REQ-MKDN-003 | Approved | Should | split | `llr_23_markdown_docs.42`, `llr_23_markdown_docs.43` | implemented | merged: REQ-MAN-005 duplicated the checker-when-available rule for manual pages (its groff check lands here, its absence semantics in the absence statement); split: the lint check and its absence semantics are independent obligations; merged: REQ-MAN-005 duplicated the checker-when-available rule for manual pages (its absence semantics land here, its groff check in the check statement); split: the lint check and its absence semantics are independent obligations |
| REQ-MKDN-004 | Approved | Must | 1:1 | `llr_23_markdown_docs.44` | implemented |  |
| REQ-MKDN-005 | Approved | Must | split | `llr_23_markdown_docs.45`, `llr_23_markdown_docs.46` | implemented | split: REQ-MAN-004's single backend-independent golden set is stated format-neutrally here, its pure-ASCII ROFF encoding stays in the manual-page document; split: the backend-independent golden set and the single-backend build exemption are independent obligations; split: the backend-independent golden set and the single-backend build exemption are independent obligations |
| REQ-MKDN-006 | Approved | Must | split | `llr_23_markdown_docs.47`, `llr_23_markdown_docs.48` | implemented | split: the shared format-selection surface and the additive-format plus unknown-value rejection are independent obligations |
| REQ-MKDN-007 | Draft | Should | split | `llr_23_markdown_docs.49`, `llr_23_markdown_docs.50`, `llr_23_markdown_docs.51` | implemented | split: the default hint, the optional-value placeholder and the delimiter part are independent facets |
| REQ-MKDN-008 | Draft | Should | split | `llr_23_markdown_docs.52`, `llr_23_markdown_docs.53`, `llr_23_markdown_docs.54` | implemented | split: the section content, the inline-code references and the conditional omission are independent behaviors; amended: Track 2 A14 (Q14 / RRJ-F3) — the severity marker covers the fatal level next to warning; split: the section content, the inline-code references and the conditional omission are independent behaviors |
| REQ-MKDN-009 | Draft | Should | split | `llr_23_markdown_docs.55`, `llr_23_markdown_docs.56` | implemented | split: the per-entry values list and the case-insensitivity plus no-re-derivation rule are independent behaviors |
| REQ-MKDN-010 | Draft | Should | split | `llr_23_markdown_docs.57`, `llr_23_markdown_docs.58`, `llr_23_markdown_docs.59` | implemented | split: the Arguments row grammar, the ENVIRONMENT standalone grammar plus grouping, and the multi-valued-default plus hidden-skip rules are independent behaviors |
| REQ-MKDN-011 | Draft | Should | split | `llr_23_markdown_docs.60`, `llr_23_markdown_docs.61` | implemented | split: the root-page facts and the fixed section order are independent behaviors |
| REQ-MKDN-012 | Draft | Must | split | `llr_23_markdown_docs.62`, `llr_23_markdown_docs.63` | implemented | split: the non-goal exclusion and the golden-coverage plus format-parity obligations are independent obligations |
| REQ-MKDN-013 | Implemented | Should | 1:1 | `llr_23_markdown_docs.64` | implemented |  |

## Synthesized statements (no legacy UID)

| Statement | Status | Decision |
|---|---|---|
| `hlr_10_docgen_markdown.1` | implemented | umbrella: groups FUNC-MKDN-001, FUNC-MKDN-004 |
| `hlr_10_docgen_markdown.2` | implemented | umbrella: groups FUNC-MKDN-002 |
| `hlr_10_docgen_markdown.3` | implemented | umbrella: groups FUNC-MKDN-003, REQ-MKDN-001, REQ-MKDN-006 |
| `hlr_10_docgen_markdown.4` | implemented | umbrella: groups FUNC-MKDN-005, FUNC-MKDN-006, FUNC-MKDN-007, FUNC-MKDN-009 |
| `hlr_10_docgen_markdown.5` | implemented | umbrella: groups FUNC-MKDN-008, FUNC-MKDN-015, REQ-MKDN-007, REQ-MKDN-009 |
| `hlr_10_docgen_markdown.6` | implemented | umbrella: groups FUNC-MKDN-011, FUNC-MKDN-012, FUNC-MKDN-014, REQ-MKDN-008, REQ-MKDN-010 |
| `hlr_10_docgen_markdown.7` | implemented | umbrella: groups FUNC-MKDN-010, FUNC-MKDN-013, REQ-MKDN-011 |
| `hlr_10_docgen_markdown.8` | implemented | umbrella: groups REQ-MKDN-013 |
| `hlr_10_docgen_markdown.9` | implemented | umbrella: groups FUNC-MKDN-016, FUNC-MKDN-017 |
| `hlr_10_docgen_markdown.10` | implemented | umbrella: groups FUNC-MKDN-018, FUNC-MKDN-019 |
| `hlr_10_docgen_markdown.11` | implemented | umbrella: groups REQ-MKDN-002, REQ-MKDN-003, REQ-MKDN-004, REQ-MKDN-005, REQ-MKDN-012 |
| `hlr_10_docgen_markdown.12` | implemented | umbrella: groups FUNC-MKDN-020 |
| `hlr_11_style.1` | implemented | umbrella: groups FUNC-STYLE-020, FUNC-STYLE-021, FUNC-STYLE-022, FUNC-STYLE-023, FUNC-STYLE-024, FUNC-STYLE-025, FUNC-STYLE-026, FUNC-STYLE-027, FUNC-STYLE-028 |
| `hlr_11_style.2` | implemented | umbrella: groups FUNC-STYLE-010, FUNC-STYLE-011, FUNC-STYLE-015, FUNC-STYLE-016 |
| `hlr_11_style.3` | implemented | umbrella: groups FUNC-STYLE-012, FUNC-STYLE-013, FUNC-STYLE-077, FUNC-STYLE-078, FUNC-STYLE-079 |
| `hlr_11_style.4` | implemented | umbrella: groups FUNC-STYLE-005, FUNC-STYLE-006, FUNC-STYLE-007 |
| `hlr_11_style.5` | implemented | umbrella: groups FUNC-STYLE-070, FUNC-STYLE-071, FUNC-STYLE-072, FUNC-STYLE-073, FUNC-STYLE-074, FUNC-STYLE-075, FUNC-STYLE-076 |
| `hlr_11_style.6` | implemented | umbrella: groups FUNC-STYLE-060, FUNC-STYLE-061, FUNC-STYLE-062, FUNC-STYLE-063, FUNC-STYLE-064 |
| `hlr_11_style.7` | implemented | umbrella: groups FUNC-STYLE-080, FUNC-STYLE-081, FUNC-STYLE-082, FUNC-STYLE-083, FUNC-STYLE-084, FUNC-STYLE-085, FUNC-STYLE-086, FUNC-STYLE-087, FUNC-STYLE-088, FUNC-STYLE-089, FUNC-STYLE-089B, FUNC-STYLE-091 |
| `hlr_11_style.8` | implemented | umbrella: groups FUNC-STYLE-030, FUNC-STYLE-031, FUNC-STYLE-032, FUNC-STYLE-033, FUNC-STYLE-034, FUNC-STYLE-035, FUNC-STYLE-036, FUNC-STYLE-037 |
| `hlr_11_style.9` | implemented | umbrella: groups FUNC-STYLE-040, FUNC-STYLE-041, FUNC-STYLE-042, FUNC-STYLE-043, FUNC-STYLE-044, FUNC-STYLE-045, FUNC-STYLE-046 |
| `hlr_11_style.10` | implemented | umbrella: groups FUNC-STYLE-050, FUNC-STYLE-051, FUNC-STYLE-052 |
| `hlr_12_reflow.1` | implemented | umbrella: groups FUNC-REFLOW-010, FUNC-REFLOW-011, FUNC-REFLOW-012, FUNC-REFLOW-013, FUNC-REFLOW-014, FUNC-REFLOW-015, FUNC-REFLOW-016, FUNC-REFLOW-017 |
| `hlr_12_reflow.2` | implemented | umbrella: groups FUNC-REFLOW-009, FUNC-REFLOW-052, FUNC-REFLOW-053, FUNC-REFLOW-054 |
| `hlr_12_reflow.3` | implemented | umbrella: groups FUNC-REFLOW-020, FUNC-REFLOW-021, FUNC-REFLOW-022, FUNC-REFLOW-023, FUNC-REFLOW-024 |
| `hlr_12_reflow.4` | implemented | umbrella: groups FUNC-REFLOW-025, FUNC-REFLOW-026 |
| `hlr_12_reflow.5` | implemented | umbrella: groups FUNC-REFLOW-027, FUNC-REFLOW-028, FUNC-REFLOW-029 |
| `hlr_12_reflow.6` | implemented | umbrella: groups FUNC-REFLOW-030, FUNC-REFLOW-031, FUNC-REFLOW-032, FUNC-REFLOW-033, FUNC-REFLOW-034 |
| `hlr_12_reflow.7` | implemented | umbrella: groups FUNC-REFLOW-040, FUNC-REFLOW-041, FUNC-REFLOW-042, FUNC-REFLOW-043, FUNC-REFLOW-044, FUNC-REFLOW-045, FUNC-REFLOW-046 |
| `hlr_12_reflow.8` | implemented | umbrella: groups FUNC-REFLOW-050, FUNC-REFLOW-051 |
| `hlr_12_reflow.9` | implemented | umbrella: groups FUNC-REFLOW-060, FUNC-REFLOW-061, FUNC-REFLOW-062 |
| `hlr_12_reflow.10` | implemented | umbrella: groups FUNC-REFLOW-005, FUNC-REFLOW-006, FUNC-REFLOW-008 |
| `hlr_12_reflow.11` | implemented | umbrella: groups FUNC-REFLOW-007 |
| `hlr_13_nfr.1` | implemented | umbrella: groups NFR-COMPAT-001, NFR-COMPAT-002 |
| `hlr_13_nfr.2` | implemented | umbrella: groups NFR-DEP-001, NFR-DEP-002 (NFR-DEP-003 retired in pass-3: readline/ncurses moot, see legacy_dispositions.yaml) |
| `hlr_13_nfr.3` | implemented | umbrella: groups NFR-ARCH-001, NFR-ARCH-002 |
| `hlr_13_nfr.4` | implemented | umbrella: groups NFR-ARCH-004 (NFR-ARCH-003 retired in pass-3: the functional/simple interface was the ADR-0002 applicative idea, see legacy_dispositions.yaml) |
| `hlr_1_cli_commands.1` | implemented | umbrella: groups FUNC-CMD-001, FUNC-CMD-002, FUNC-CMD-003, FUNC-CMD-006, FUNC-CMD-007, FUNC-CMD-008 |
| `hlr_1_cli_commands.2` | implemented | umbrella: groups FUNC-CMD-010, FUNC-CMD-011, FUNC-CMD-012, FUNC-CMD-013, FUNC-CMD-014, FUNC-CMD-015; amended (human decision 2026-10-14, W5-Q1): the help and version subcommands exist only on a root that declares at least one sub-command of its own (llr_1_cmd.6) |
| `hlr_1_cli_commands.3` | implemented | umbrella: groups FUNC-CMD-009, FUNC-CMD-022 |
| `hlr_1_cli_commands.4` | implemented | umbrella: groups FUNC-CMD-004, FUNC-CMD-005, FUNC-HOOK-001, FUNC-HOOK-002, FUNC-HOOK-003, FUNC-HOOK-004, FUNC-HOOK-005, FUNC-HOOK-006, FUNC-HOOK-007 |
| `hlr_1_cli_commands.5` | implemented | umbrella: groups FUNC-CMD-016, FUNC-CMD-017, FUNC-CMD-018, FUNC-CMD-019, FUNC-CMD-020, FUNC-CMD-021 |
| `hlr_1_cli_commands.6` | implemented | umbrella: groups FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005 |
| `hlr_1_cli_commands.7` | implemented | umbrella: groups FUNC-VCAR-001, FUNC-VCAR-002, FUNC-VCAR-003, FUNC-VCAR-004, FUNC-VCAR-005, FUNC-VCAR-006, FUNC-VCAR-007 |
| `hlr_1_cli_commands.8` | implemented | umbrella: groups FUNC-ECN-001, FUNC-ECN-002, FUNC-ECN-003, FUNC-ECN-004, FUNC-ECN-005, FUNC-ECN-006, FUNC-ECN-007, FUNC-ECN-008, FUNC-ECN-009, FUNC-ECN-010, FUNC-ECN-011. FUNC-ECN-011 decision (ADR-0043 D2, D13, D14): the context result is the private Option_Result (On_Command_Line, Has_Bound_Value, Get_Value) and a Last_Wins option is seen as its last occurrence only |
| `hlr_1_cli_commands.9` | implemented | umbrella: groups REQ-EXIT-001, REQ-EXIT-002, REQ-EXIT-003, REQ-EXIT-004, REQ-EXIT-005, REQ-EXIT-006, REQ-EXIT-007, REQ-EXIT-008, REQ-EXIT-009 |
| `hlr_2_cli_parsing.1` | implemented | umbrella: groups FUNC-PARSE-001, FUNC-PARSE-017, FUNC-PARSE-018, FUNC-PARSE-019, FUNC-PARSE-021 |
| `hlr_2_cli_parsing.2` | implemented | umbrella: groups FUNC-PARSE-002, FUNC-PARSE-003, FUNC-PARSE-006, FUNC-PARSE-020 |
| `hlr_2_cli_parsing.3` | implemented | umbrella: groups FUNC-PARSE-004, FUNC-PARSE-008, FUNC-PARSE-009, FUNC-PARSE-010, FUNC-PARSE-011, FUNC-PARSE-012, FUNC-PARSE-013, FUNC-PARSE-016 |
| `hlr_2_cli_parsing.4` | implemented | umbrella: groups FUNC-PARSE-006, FUNC-PARSE-022 |
| `hlr_2_cli_parsing.5` | implemented | umbrella: groups FUNC-PARSE-005, FUNC-PARSE-027 |
| `hlr_2_cli_parsing.6` | implemented | umbrella: groups FUNC-PARSE-014, FUNC-PARSE-024 |
| `hlr_2_cli_parsing.7` | implemented | umbrella: groups FUNC-PARSE-025, FUNC-PARSE-026 |
| `hlr_2_cli_parsing.8` | implemented | umbrella: groups FUNC-PARSE-015, FUNC-PARSE-029, FUNC-PARSE-030 |
| `hlr_2_cli_parsing.9` | implemented | umbrella: groups FUNC-PARSE-007, FUNC-PARSE-023 |
| `hlr_2_cli_parsing.10` | implemented | umbrella: groups FUNC-PARSE-028 |
| `hlr_3_cli_validation.1` | implemented | umbrella: groups FUNC-VAL-001, FUNC-VAL-016 |
| `hlr_3_cli_validation.2` | implemented | umbrella: groups FUNC-CS-001, FUNC-CS-002, FUNC-CS-003, FUNC-CS-005, FUNC-CS-008, FUNC-CS-009, FUNC-CS-010, FUNC-CS-011, FUNC-CS-012, FUNC-CS-013 |
| `hlr_3_cli_validation.3` | implemented | umbrella: groups FUNC-CE-001, FUNC-CE-002 |
| `hlr_3_cli_validation.4` | implemented | umbrella: groups FUNC-VAL-002, FUNC-VAL-006, FUNC-CS-006, FUNC-CS-007 |
| `hlr_3_cli_validation.5` | implemented | umbrella: groups FUNC-VAL-003, FUNC-VAL-011, FUNC-VAL-017 |
| `hlr_3_cli_validation.6` | implemented | umbrella: groups FUNC-VAL-010, FUNC-VAL-012, FUNC-VAL-013, FUNC-VAL-014, FUNC-VAL-015.  amended: Track 2 A8 (Q8) — the statement said "short-circuiting on the first error"; the human ruled that validation collects by default but stops at the first blocking failure (a declared fatal rule, or a rule that cannot be evaluated soundly because a referenced value is unusable).  amended: Track 2 A14 (Q14) — the blocking classification is exact: only a value-dependent leaf actually evaluated on the failing path reading a conversion-failed value blocks; a presence-only leaf and a short-circuited branch do not. |
| `hlr_3_cli_validation.7` | implemented | umbrella: groups FUNC-VAL-008, FUNC-VAL-009 |
| `hlr_3_cli_validation.8` | implemented | umbrella: groups FUNC-VAL-007, FUNC-CS-004 |
| `hlr_3_cli_validation.9` | implemented | umbrella: groups FUNC-VAL-004, FUNC-VAL-005; wording clarified 2026-11-03 (human decision: in-house Damerau-Levenshtein replaces the distance crate): the distance is optimal string alignment, not plain Levenshtein |
| `hlr_4_cli_help.1` | implemented | umbrella: groups FUNC-HELP-001 |
| `hlr_4_cli_help.2` | implemented | umbrella: groups FUNC-HELP-004 |
| `hlr_4_cli_help.3` | implemented | umbrella: groups FUNC-HELP-005, FUNC-HELP-006, FUNC-HELP-007, FUNC-HELP-008, FUNC-HELP-017, FUNC-HELP-020, FUNC-HELP-021 |
| `hlr_4_cli_help.4` | implemented | umbrella: groups FUNC-HELP-013, FUNC-HELP-014, FUNC-HELP-015 |
| `hlr_4_cli_help.5` | implemented | umbrella: groups FUNC-HELP-003, FUNC-HELP-009, FUNC-HELP-010, FUNC-HELP-011, FUNC-HELP-012, FUNC-HELP-018, FUNC-HELP-019 |
| `hlr_4_cli_help.6` | implemented | umbrella: groups FUNC-HELP-016 |
| `hlr_4_cli_help.7` | implemented | umbrella: groups FUNC-HELP-002 |
| `hlr_4_cli_help.8` | implemented | umbrella: groups REQ-TOPIC-001, REQ-TOPIC-002, REQ-TOPIC-003, REQ-TOPIC-004, REQ-TOPIC-005, REQ-TOPIC-006, REQ-TOPIC-007, REQ-TOPIC-008, REQ-TOPIC-009 |
| `hlr_4_cli_help.9` | implemented | umbrella: groups FUNC-DOCF-001, FUNC-DOCF-002, FUNC-DOCF-003, FUNC-DOCF-004 |
| `hlr_5_cli_diagnostics.1` | implemented | umbrella: groups FUNC-DIAG-001, FUNC-DIAG-002, FUNC-DIAG-003, FUNC-DIAG-004, FUNC-DIAG-005 |
| `hlr_5_cli_diagnostics.2` | implemented | umbrella: groups FUNC-DIAG-006, FUNC-DIAG-007, FUNC-DIAG-008, FUNC-DIAG-009 |
| `hlr_5_cli_diagnostics.3` | implemented | umbrella: groups FUNC-DIAG-010, FUNC-DIAG-011 |
| `hlr_5_cli_diagnostics.4` | implemented | umbrella: groups FUNC-DIAG-012, FUNC-DIAG-013 |
| `hlr_5_cli_diagnostics.5` | implemented | umbrella: groups FUNC-I18N-001, FUNC-I18N-002, FUNC-I18N-003 |
| `hlr_5_cli_diagnostics.6` | implemented | umbrella: groups FUNC-I18N-004, FUNC-I18N-005, FUNC-I18N-006 |
| `hlr_6_cli_env_config.1` | implemented | umbrella: groups FUNC-ENV-001, FUNC-ENV-002, FUNC-ENV-003, FUNC-ENV-004, FUNC-ENV-005, FUNC-ENV-006, FUNC-ENV-007, FUNC-ENV-008, FUNC-ENV-009, FUNC-ENV-010, FUNC-ENV-011, FUNC-ENV-012, FUNC-ENV-013 and FUNC-ENV-014. |
| `hlr_6_cli_env_config.2` | implemented | umbrella: groups REQ-ENVPREF-001 and REQ-ENVPREF-002, and the option-bound environment binding FUNC-SHELL-002, FUNC-SHELL-002-A, FUNC-SHELL-002-B, FUNC-SHELL-002-C, FUNC-SHELL-002-D, FUNC-SHELL-002-E, FUNC-SHELL-002-F, FUNC-SHELL-002-G and FUNC-SHELL-002-H, absorbed from the shell HLR whose umbrella duplicated this one (Q-R5). |
| `hlr_6_cli_env_config.3` | implemented | umbrella: groups FUNC-CONF-001, FUNC-CONF-002, FUNC-CONF-003, FUNC-CONF-010, FUNC-CONF-013, FUNC-CONF-021 and FUNC-CONF-051. amended (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answers A1-A6): the one centralised runtime-overridable defaults surface is withdrawn; tunables are per root (layout, help palette, suggestion policy), the terminal width stays process-wide (A4), wording goes through the i18n seam (A3), completion limits are dropped (A5); FUNC-CONF-011, -012, -020 and -030 are retired (legacy_dispositions.yaml). |
| `hlr_6_cli_env_config.4` | implemented | umbrella: groups FUNC-CONF-040. |
| `hlr_6_cli_env_config.5` | implemented | umbrella: groups FUNC-CONF-052. |
| `hlr_7_cli_shell.1` | implemented | umbrella: groups FUNC-SHELL-003, FUNC-SHELL-003-A, FUNC-SHELL-003-B, FUNC-SHELL-003-C, FUNC-SHELL-003-D, FUNC-SHELL-003-E, FUNC-SHELL-003-F. |
| `hlr_7_cli_shell.2` | implemented | umbrella: groups FUNC-SHELL-011, FUNC-SHELL-011-A, FUNC-SHELL-011-B, FUNC-SHELL-011-C, FUNC-SHELL-011-D, FUNC-SHELL-011-E, FUNC-SHELL-011-F, FUNC-SHELL-011-G. |
| `hlr_7_cli_shell.3` | implemented | umbrella: groups FUNC-SHELL-001, FUNC-SHELL-004, FUNC-SHELL-009, FUNC-SHELL-012, FUNC-SHELL-013, FUNC-SHELL-016. |
| `hlr_7_cli_shell.4` | implemented | umbrella: groups FUNC-SHELL-005, FUNC-SHELL-014, FUNC-SHELL-015, FUNC-SHELL-017, FUNC-SHELL-018, FUNC-SHELL-019, FUNC-SHELL-020. |
| `hlr_7_cli_shell.5` | implemented | umbrella: groups FUNC-SHELL-006, FUNC-SHELL-007, FUNC-SHELL-008, FUNC-SHELL-010. |
| `hlr_8_cli_ir_dump.1` | implemented | umbrella: groups REQ-IRJSON-002, REQ-IRJSON-003 |
| `hlr_8_cli_ir_dump.2` | implemented | umbrella: groups REQ-IRJSON-007 |
| `hlr_8_cli_ir_dump.3` | implemented | umbrella: groups REQ-IRJSON-008 |
| `hlr_8_cli_ir_dump.4` | implemented | umbrella: groups REQ-IRJSON-009, REQ-IRJSON-010 |
| `hlr_8_cli_ir_dump.5` | implemented | umbrella: groups REQ-IRJSON-012, REQ-IRJSON-018, REQ-IRJSON-019 |
| `hlr_8_cli_ir_dump.6` | implemented | umbrella: groups REQ-IRJSON-006, REQ-IRJSON-013 |
| `hlr_8_cli_ir_dump.7` | implemented | umbrella: groups REQ-IRJSON-014, REQ-IRJSON-015, REQ-IRJSON-017 |
| `hlr_8_cli_ir_dump.8` | implemented | umbrella: groups REQ-IRJSON-011, REQ-IRJSON-016 |
| `hlr_8_cli_ir_dump.9` | implemented | umbrella: groups REQ-IRJSON-020 |
| `hlr_8_cli_ir_dump.10` | implemented | umbrella: groups REQ-IRJSON-022 |
| `hlr_8_cli_ir_dump.11` | implemented | umbrella: groups REQ-IRJSON-021 |
| `hlr_8_cli_ir_dump.12` | implemented | umbrella: groups REQ-IRJSON-004, REQ-IRJSON-005 |
| `hlr_8_cli_ir_dump.13` | implemented | umbrella: groups REQ-IRJSON-001 |
| `hlr_9_docgen_man.1` | implemented | umbrella: groups FUNC-MAN-001, FUNC-MAN-003, REQ-MAN-001, REQ-MAN-002, REQ-MAN-003, REQ-MAN-005, REQ-MAN-006 |
| `hlr_9_docgen_man.2` | implemented | umbrella: groups FUNC-MAN-002, FUNC-MAN-013, FUNC-MAN-014, REQ-MAN-004 |
| `hlr_9_docgen_man.3` | implemented | umbrella: groups FUNC-MAN-004, FUNC-MAN-010, FUNC-MAN-011, FUNC-MAN-015, FUNC-MAN-021 |
| `hlr_9_docgen_man.4` | implemented | umbrella: groups FUNC-MAN-005, FUNC-MAN-006, FUNC-MAN-007, FUNC-MAN-008 |
| `hlr_9_docgen_man.5` | implemented | umbrella: groups FUNC-MAN-009, FUNC-MAN-012 |
| `hlr_9_docgen_man.6` | implemented | umbrella: groups FUNC-MAN-016, FUNC-MAN-017, FUNC-MAN-018, FUNC-MAN-019, FUNC-MAN-020, FUNC-MAN-025, FUNC-MAN-026, REQ-MAN-007, REQ-MAN-008 |
| `hlr_9_docgen_man.7` | implemented | umbrella: groups REQ-MAN-009, REQ-MAN-010, REQ-MAN-011, REQ-MAN-012, REQ-MAN-013, REQ-MAN-014, REQ-MAN-015, REQ-MAN-016 |
| `hlr_9_docgen_man.8` | implemented | umbrella: groups REQ-MAN-017 |
| `hlr_9_docgen_man.9` | implemented | umbrella: groups FUNC-MAN-023, FUNC-MAN-024 |
| `llr_12_help.21` | approved | synthesized: Track 2 decision A23 (help extension contract v2, pull facade), ADR-0036, design-gate answer A1 (b) — the v1 callback received a 754 KB to 1.9 MB Help_Section by value (KI-040); v2 hands it the owning handle plus a position and takes back a styled, ANSI-free Terminal_Buffer (ADR-0019), so the contract survives the pending renderer migration to styled spans unchanged. Refines the override mechanism of llr_12_help.3. |
| `llr_12_help.22` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §4.2, §5.1) — the facade a custom renderer pulls content through instead of receiving a section value. Sections are identified by position (A23 allowed "Section_Kind or section identity"): unique even if several custom sections exist later, and every precondition reduces to a bound check provable from Section_Count's postcondition. Width and program name, formerly reached through Help.Test_Seam, become public queries. amended (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answers A1 and A6): Layout_Of and Styles_Of expose the per-root layout and palette snapshotted into the document, so a section renderer lays out and styles like the default renderer. |
| `llr_12_help.23` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §5.2) — the section-level part of the pull facade, replacing the fields of the Help_Section record that is no longer public (llr_12_help.28). |
| `llr_12_help.24` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §4.5, §5.3, §5.4) — one normalised group model instead of two entry families, so a renderer walks every list section with one nested loop whose bounds follow from the postconditions. Definition_Entry stays a public value (at most 8 KiB, llr_12_help.27). |
| `llr_12_help.25` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §5.5), A1 — picocli's help.optionList() from inside a section renderer. The unstyled interim buffer is a recorded limitation: the default path still produces ANSI inside a String_Type, which must never be lifted into a Terminal_Buffer; the signature is final. |
| `llr_12_help.26` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §5.6, §9.3) — the handle lifetime is enforced by Ada's mode and limitedness rules, not by documentation; release on every path is the W2-RL2 (A22) behavior, restated for the v2 callback; the nested-generation stack probe bounds the worst nesting the contract permits. |
| `llr_12_help.27` | approved | synthesized: Track 2 decision A23, ADR-0036, design-gate answer A4 — records the 8 KiB threshold as a requirement and gives the positive compile probe of check_help_surface.sh (run per backend by run-all-backends.sh) a --@covers target. By-reference passing of a large by-copy record is a GNAT choice, not a language guarantee (RM 6.2); bounding every crossing object removes the dependency on it (AoRTE by design). Amended: help-extension-contract-v2 A8 (human, 2026-10-10) — Example_Vector measured 10,248 B on vss at Max_Examples = 64; it leaves the public surface and examples are read through Root_Command.Example_Count / Example_At (option c of Q8). |
| `llr_12_help.28` | approved | synthesized: Track 2 decision A23, ADR-0036, design-gate answer A2 (a) — split Help.Layout: the string primitives stay public (aclida_reflow is not a dependency of aclida_cli), the two primitives that take a 47 KB to 121 KB Definition_List move to a private child, so an application can no longer declare a list-sized or section-sized help object. Pinned by the negative compile probes of check_help_surface.sh. |
| `llr_12_help.29` | approved | synthesized: Track 2 decision A23, ADR-0036 (tech spec §5.10), design-gate answer A3 (a) — the builder allocated every section, group list, definition list, registry copy and command copy through local access types and never freed them (about 20 MB per --help on standard, 50 MB on vss, static reading). In-place construction through the section vector's reference accessor removes the temporaries and the last internal by-value Help_Section passing at once. |
| `llr_12_help.30` | implemented | amended (human decision 2026-10-14, W5-Q1): the built-in help and version sub-commands are matched only on a root that declares at least one sub-command of its own; on a leafless root their words are ordinary positionals, while the completion command stays reachable. The prior synthesized statement documented the KI-026 behaviour as it stood on 2026-10-14. |
| `llr_12_help.31` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the structural equality of Options_Format_Config (root_command.ads 2042) has no LLR; the statement follows its declared contract; r1: stated as if-and-only-if, as the predefined equality of a configuration. |
| `llr_12_help.32` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the validity rules of Is_Valid_Options_Format_Config (root_command.adb 3418-3462, the section 4.7.4 rules named in its comments) have no LLR; Set_Options_Format_Config's assertion on an invalid configuration is not part of this statement (design-out lot P7e); r2: stated as if-and-only-if, which Is_Valid_Options_Format_Config is (every rule returns False, the end returns True). |
| `llr_12_help.33` | implemented | human decision 2026-11-24, Q7 and Q3 (validate and return a Result at the public entry points of Off units): the explicit Assertion_Error and the precondition of Set_Options_Format_Config are replaced by an error result. Q3 is answered by Q7; the query Is_Valid_Options_Format_Config stays public. |
| `llr_15_diagnostics.15` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the silence for a declared but not given deprecated option is stated as its own clause, the counterpart of llr_15_diagnostics.12; no test may rely on it without this statement. |
| `llr_15_diagnostics.16` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the name of an option with no typed spelling is its declared name (Typed_Name_Of, root_command.adb 4447-4460, the branch with no command-line word); llr_15_diagnostics.8 covers typed spellings only; r2: the statement covers a relationship or typed rule, as llr_15_diagnostics.7 does (Constraint_Diagnostic serves both). |
| `llr_15_diagnostics.17` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): Field_Loc (root_command.adb 666-673) returns the whole value location when the value has no command-line word, so a field of an environment value has no span; llr_15_diagnostics.7 and .8 do not state it. |
| `llr_15_diagnostics.18` | implemented | D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md): new requirement, the involvement of a failed rule has no fixed capacity (D-m, Involvement_List) |
| `llr_16_i18n.7` | approved | synthesized (Track 2 A29, ADR-0037, config-v2 design-gate answer A3): installing any callback switches templated messages to the D4 path where the framework substitutes nothing; with the Config text fields removed, the helper keeps an override-only callback to a few lines. Pure and SPARK_Mode On (proof: absence of run-time errors, total without Pre); scanned through To_Wide_Wide_String so it is backend-portable. A50 (human, 2026-10-12): the representational-limit fallback of the proved total implementation is stated (config-v2 re-review P1). |
| `llr_16_i18n.8` | implemented | T3-11 H.Q1, H.Q4, 2026-11-17: the translator is a carrier of ADR-0042 (record-and-contain, B-CB); containment is in the call-site helpers, which own the default text. Standalone Generate_Help propagates (H.Q4). |
| `llr_16_i18n.9` | implemented | T3-11 H.Q1, H.Q6, 2026-11-17: one failure disables the translator for the run; the guard is restored with the reported list at the rollback sites (lot 5, llr_16_i18n.8 is unaffected). |
| `llr_16_i18n.10` | implemented | T3-11 H.Q1, 2026-11-17: the run's observer records the failure as a numbered callback-error (llr_7_exit_codes.20); the bounded text keeps the containment total (no unbounded buffer fed by a translator message). |
| `llr_16_i18n.11` | implemented | T3-11 H.Q5, 2026-11-17: rule and audit in this work. Lot 2, 2026-11-20: one registry of the run's sensitive values; equality or whole delimited occurrence at the seam, occurrence replacement of opaque text at its source (human decision 2026-11-20: no substring masking of framework parameters, no length threshold, never leaking has priority); covered by the redaction tests of the seam and of the run (T9). |
| `llr_19_config.5` | approved | retired in place (Track 2 A29, ADR-0037, config-v2 design-gate answers A1 and A3): FUNC-CONF-011 (String_Default_Func fields for titles, tags and the usage prefix) is retired in legacy_dispositions.yaml; this slot states the replacement contract, one text-override path through the i18n seam, so no statement is renumbered. |
| `llr_19_config.6` | approved | retired in place (Track 2 A29, ADR-0037, config-v2 design-gate answers A1 and A3): FUNC-CONF-012 (Config fields for annotation prefixes and suffixes) is retired in legacy_dispositions.yaml; the annotation templates were derived from the active Config fragments (i18n.md §4.4 D4), which made the msgid set run-time dependent; they become fixed literals (llr_16_i18n.6). |
| `llr_19_config.7` | approved | retired in place (Track 2 A29, ADR-0037, config-v2 design-gate answer A1): FUNC-CONF-020 (Config Msg_* error templates, never read by the error factories) is retired in legacy_dispositions.yaml; this slot states the replacement contract, the i18n seam. |
| `llr_19_config.9` | approved | retired in place (Track 2 A29, ADR-0037, config-v2 design-gate answer A5): FUNC-CONF-030 (Default_Max_Completion_Items and Config.Max_Completion_Items, never read) is retired in legacy_dispositions.yaml; no surveyed framework caps candidates and the shells page them, so this slot states the absence of a cap. |
| `llr_19_config.13` | approved | synthesized (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answer A6): the process-wide Aclida.Defaults.Help_Styles record had no owning requirement; its thirteen help roles become a per-root palette snapshotted into the help document, consistent with Help_Layout (A1). The unread roles Error_Hint, Suggestion_Invalid, Example_Code and Hyperlink are removed; the error roles move to llr_19_config.14. Parent hlr_6_cli_env_config.3 (the runtime-overridable configuration umbrella) chosen over hlr_4_cli_help.6 (layout fit) because the statement is about where a tunable lives, not how help fits the width. |
| `llr_19_config.14` | approved | synthesized (Track 2 A29 / A33, ADR-0037, config-v2 design-gate answer A6): the standalone error formatter has no root, so its three Help_Styles roles (Error_Message, Argument_Name, Suggestion_Valid renamed Suggestion) plus Command_Name become an explicit parameter with a default instead of a global read; default output is byte-identical. |
| `llr_19_config.15` | approved | added (human decision 2026-11-03, replace the distance crate with an in-house proved Damerau-Levenshtein): the vendored distance crate instantiated on user input is replaced by Aclida.CLI.Damerau_Levenshtein, a proved optimal string alignment distance whose rows are bounded by the cap; the cap bounds the input of that computation, so llr_19_config.10 keeps its capacity meaning and the suggestion output for in-cap inputs is unchanged. |
| `llr_1_cmd.17` | implemented | synthesized: Track 2 review remediation, human answer A12 option A (absorbing N5 / opus:F23) — the chain cursor was package-level state shared by every invocation.  The public Middleware_Procedure / Next_Procedure profiles stay unchanged (the tests derive from them), so the per-invocation behaviour is realized by save/restore of the innermost active chain plus a Finished guard. A15 (RRD3-F3) sharpens the guard: the `Finished` flag only covered the case where the first Next reached the handler, so consumption is now tracked per middleware invocation by a continuation flag, covering a short-circuiting downstream middleware too. Release-prep batch (human, 2026-10-14), FG-7 / W-RS3: the statement held three "shall"; the second-Next clause moved to llr_1_cmd.20 (split like A56); .17 is reworded to one "shall", its meaning unchanged. Track 2 remnants study § H Q1 (2026-11-20): the earlier wording said a nested ``Run`` leaves the outer chain undisturbed, which contradicted the rejection of a nested ``Run`` (llr_1_cmd.18, ADR-0013). The statement is restricted to a nested ``Execute_Command`` inside one run; the nested ``Run`` is rejected permanently. The tests that cite .17 (aclida_execution_tests Test_Nested_Middleware_Chains_Independent, aclida_middleware_outcome_tests Test_Nested_Run_Raise_Does_Not_Change_Outer_Status) exercise nested ``Execute_Command`` and need no annotation change. |
| `llr_1_cmd.18` | implemented | synthesized: Track 2 review remediation, human answer A15 option B — full re-entrancy is impossible without moving per-run argument storage out of the command declarations (then recorded as a post-release architecture item; dropped 2026-11-20, Track 2 remnants study § H Q1 — the rejection is a permanent contract), so nested Run is explicitly unsupported and detected.  The defined error exit was chosen over a `Pre => not Run_In_Progress` contract because the caller (a handler, hook or middleware) cannot reasonably prove the outer run is over and the detection must be loud and testable; the contract variant would turn a configuration mistake into an `Assertion_Error` or UB instead of a documented exit code. A17 (RRD4-F1 / RRD4-F2) tightens the contract: the injected-sink overload previously installed its sinks before the flag check, so a nested injected call printed its rejection on the nested call's stderr, and the rejection text was rendered through ``Diag_Render.Render``, whose translation-seam consultation a raising host callback could turn into an escaping exception.  The gate is now a single factored helper called first by every overload, and the line is a fixed untranslated buffer written straight to the outer stderr sink (choosing the fixed text over the diagnostic renderer preserves the previous rendered wording byte-for-byte). |
| `llr_1_cmd.19` | implemented | synthesized: Track 2 review remediation, human answer A7 (N1 / opus:F19) — the flat execution record carried an error message on success and a hard-coded ``Exit_Code => 1`` on the no-handler and hook-rejection statuses.  The discriminated shape removes the meaningless code; Root_Command's mapping keeps every observable exit code identical.  A21 (W2-RI-R1 / W2-RI2) tightens the shape further: the exit code sits in the variant part itself (``Success_Exit_Code`` / ``Error_Exit_Code``, the distinct names Ada requires) and ``Has_Exit_Code`` is a function of ``Status``, so the type cannot represent a code-bearing status without a code or a non-code status with one. |
| `llr_1_cmd.20` | implemented | split from llr_1_cmd.17 — release-prep batch (human, 2026-10-14), FG-7 / W-RS3: .17 held three "shall"; its second-Next clause (A12 option A, sharpened by A15 / RRD3-F3) becomes this statement, the same split as A56 (llr_17_env.24).  Behaviour unchanged. |
| `llr_1_cmd.21` | implemented | ADR-0042, layer 3: the package variable Chain_State is removed (the known residual of layer 1, P-CB: reachable from a predicate that re-enters an execution API).  The continuation becomes an explicit value, as in the carrier study prototype m1 (docs/plans/studies/carrier-options-2026-11.md, appendix A). Scope narrowed to nested chains inside one run: Track 2 remnants study § H Q1 (2026-11-20) — a nested public Run is rejected permanently (llr_1_cmd.18); full re-entrancy is dropped. |
| `llr_1_cmd.22` | implemented | E-pull step 8 (2026-11-08, human decision): strict first failure wins for the exit code (the freeze of llr_1_cmd.34) and every later failure text is reported once, wherever it stands in the message. The pins: Test_Outer_Error_Then_Handler_Exit_Is_Frozen, Test_Repeated_Failure_Text_Is_Reported_Once. human decision 2026-11-05, ADR-0042 §3 applied to middleware: the hook and predicate exception policy.  Human decision 2026-11-05 (layer 3 review): a raising middleware is aligned on a middleware error, so the post-handler hooks and the finalizers still run.  The nesting rule chosen for layer 3: the outcome of the chain below a middleware that called Next is kept; its own later effects are discarded.  Known limit: effects the middleware made before its Next survive a raise after that Next, because they precede the inner outcome in the same state. human decision 2026-11-05 (layer 4): the raise is recorded in the run's context before the post-handler hooks and the finalizers run, so they observe the callback error (first failure wins); the middleware's own error after Next is kept as the run's status (judgement accepted). human decision 2026-11-05, ADR-0042 §3 applied to the handler (layer 4): the handler's exception is the inner outcome (llr_1_cmd.24), so the clause on propagation is replaced. human decision 2026-11-07: first failure wins for every failure, not only a raise. A plain middleware or handler error is kept against a later error, exit code or rejection; a rejection after a recorded failure keeps its status and reports its own message after "; " (llr_3_hooks.14). The outcome of a raise is decided on the state at the raise, so an error or exit code that an outer frame sets after it does not replace the raise. Implemented by Aclida.CLI.Context.Set_Error (the first message and exit code are kept; Get_Last_Error_Message keeps the latest text), Aclida.CLI.Hooks.Execute_Hooks_At_Point (Outcome_Rejected_After_Failure) and Aclida.CLI.Execution.Execute_Command. human decision 2026-11-07 (review of d175042, confirmed): the exit code of a recorded failure is frozen against later hooks and later middleware frames; the later texts are reported after the first. Implemented by Aclida.CLI.Context.Record_Failure, Append_Failure_Text and Set_Exit_Code (frozen while In_Hook), Aclida.CLI.Hooks (In_Hook around each hook) and Aclida.CLI.Middleware_Chain.Callbacks (exit restored after a Next that failed). human decision 2026-11-07 (review of c51982c): a recorded failure is not erased by Clear_Error from a hook or from a middleware after its Next (the same freeze as the exit code, Failure_Frozen). A rejection that sets no text of its own reports the default rejection text of its point after the recorded failure, once; a rejection that sets its own text reports that text, once. A later text is skipped only when it equals the first failure's message or the text appended last; texts are never compared as parts of the message. human decision 2026-11-07 (review of acebdf9): the freeze of a middleware frame after its Next applies only when a failure was written while that Next ran (Error_Write_Count changed); a Next that succeeds with no failure below leaves the frame's own Set_Error and Set_Exit_Code free. Implemented by Aclida.CLI.Middleware_Chain.Callbacks.Proceed (Frozen_Below set only on that condition). human decision 2026-11-08 (first failure wins across the phases): a phase transition never erases a recorded failure. Aclida.CLI.Context.Set_Phase keeps the error phase while a failure is recorded (Clear_Error ends it), so a middleware's error recorded before its Next keeps its status, exit code and message when a handler or a middleware below raises. The raise is reported in the callback message, not appended to the message. The call sites are Middleware_Chain.Callbacks.Proceed (Phase_Middleware, Phase_Handler) and Execution.Execute_Command (Phase_Post_Hooks); the other Set_Phase calls there are guarded by an earlier Has_Failure check. |
| `llr_1_cmd.23` | implemented | ADR-0042, layer 3: the short-circuit that llr_1_cmd.17 and the chain-as-value design keep unchanged (llr_1_cmd.20 covers a second call). |
| `llr_1_cmd.24` | implemented | human decision 2026-11-05, ADR-0042 §3 applied to the handler (layer 4): the handler is the terminal step of the chain, so its exception takes the same policy as a middleware exception (llr_1_cmd.22) and as a hook exception (llr_3_hooks.18). The exception that a handler propagated before layer 4 (llr_7_exit_codes.17, the re-raise) no longer reaches Run_Core. Effects of the raising handler are discarded by the same snapshot and restore as for hooks. human decision 2026-11-05 (layer 4): the raise is recorded in the run's context before the post-handler hooks and the finalizers run, so they observe the callback error, its message and exit code 3 (first failure wins); a failure while the outcome is recorded propagates unconverted. |
| `llr_1_cmd.25` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; machine refinement of llr_1_cmd.20 (one-shot Next, human decision 2026-11-05, ADR-0042 § 3 layer 3) |
| `llr_1_cmd.26` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the driver checks liveness before it uses a continuation (wiring-step obligation, workflow/epull/plan.md). Amendment KI-048 P7b-2, human decision 2026-11-21: Proceed passes the token of the running frame, so a driver-side liveness check was a tautology and is removed; the liveness check is the precondition of Chain_Next (Is_Live), and the driver reports its failure as Driver_Fault (ADR-0042 § 3.3). |
| `llr_1_cmd.27` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the chain runs in registration order (llr_1_cmd.17 keeps each run's chain local) |
| `llr_1_cmd.28` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the after-parts of the enclosing frames then run in reverse registration order |
| `llr_1_cmd.29` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07 |
| `llr_1_cmd.30` | implemented | E-pull step 6 (2026-11-08): the machine asks for one predicate at a time and the driver evaluates only that predicate (Evaluate_Predicate). The number of predicates is the command's count when the pre stage returns, so a pre-stage middleware that replaces the command decides the predicates (Stage_Done, review P1). ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; prerequisites in registration order (hlr_1_cli_commands.5) |
| `llr_1_cmd.31` | implemented | E-pull step 6 (2026-11-08): the outcome of the predicate the driver evaluated alone (Evaluate_Predicate) is reported to the machine; ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the rejection is recorded as a failure by the driver (llr_1_cmd.22, first failure 2026-11-07) |
| `llr_1_cmd.32` | implemented | E-pull step 6 (2026-11-08): the raise of the predicate evaluated alone (Evaluate_Predicate) is the Callback_Raised outcome; ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; a raising predicate is a callback error (llr_2_cmd_prerequisites.10, ADR-0042 § 3, human decision 2026-11-05) |
| `llr_1_cmd.33` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; first failure wins, decided at the raise (llr_1_cmd.22, human decision 2026-11-07) |
| `llr_1_cmd.34` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; freeze rule of llr_1_cmd.22 (human decision 2026-11-07, review of acebdf9); the context enforces the freeze at wiring. E-pull step 8 (2026-11-08, human decision, plan step 8): strict first failure wins. A failure recorded before the Next freezes the exit code too, so the handler's exit 4 does not overwrite the recorded error's exit code (pinned by Test_Outer_Error_Before_Next_Freezes_Exit and Test_Outer_Error_Then_Handler_Exit_Is_Frozen; the earlier known limitation c7f4fe7d is fixed) |
| `llr_1_cmd.35` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; hook rejection (llr_3_hooks.14 for the rejection after a failure) |
| `llr_1_cmd.36` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; first failure wins (llr_1_cmd.22, human decision 2026-11-07; llr_3_hooks.14); the message text stays with the context (driver obligation, wiring step) |
| `llr_1_cmd.37` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; ADR-0042 § 3 exception policy (human decision 2026-11-05), llr_3_hooks.18 |
| `llr_1_cmd.38` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; ADR-0042 § 3 exception policy (human decision 2026-11-05), llr_3_hooks.18 |
| `llr_1_cmd.39` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; hook rejection and first failure (llr_3_hooks.14, human decision 2026-11-07) |
| `llr_1_cmd.40` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; ADR-0042 § 3 (human decision 2026-11-05), first failure (llr_1_cmd.22, 2026-11-07) |
| `llr_1_cmd.41` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; first failure wins (llr_1_cmd.22, human decision 2026-11-07) |
| `llr_1_cmd.42` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; ADR-0042 § 3 applied to the handler (layer 4, human decision 2026-11-05), llr_1_cmd.24 |
| `llr_1_cmd.43` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; first failure wins (llr_1_cmd.22, human decision 2026-11-07) |
| `llr_1_cmd.44` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the exit code propagates unchanged (llr_7_exit_codes, hlr_1_cli_commands.9) |
| `llr_1_cmd.45` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07 |
| `llr_1_cmd.46` | implemented | E-pull step 7 (2026-11-08): the driver sets the context's hook flag from the machine's indication before each machine-driven hook point (pre and post handler) and settles it back after; ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; the hook flag freezes a recorded failure (llr_1_cmd.22, human decision 2026-11-07); the context enforces it at wiring |
| `llr_1_cmd.47` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; machine refinement of llr_1_cmd.17 (per-invocation chain state) |
| `llr_1_cmd.48` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; proved by the postcondition of Next, which fixes the action kind for every Ready stage (including the pre hooks) and for each predicate count; the no-callback claim is separate (llr_1_cmd.50) |
| `llr_1_cmd.49` | implemented | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; first failure wins (llr_1_cmd.22, human decision 2026-11-07); ADR-0042 § 3 (human decision 2026-11-05) |
| `llr_1_cmd.50` | approved | ADR-0042 § 4 E-pull, S1 accepted 2026-11-07; checked by review (accepted by the human): the unit is SPARK_Mode On, so GNATprove legality forbids a call through an access-to-subprogram value; the with clauses name only Aclida.Defaults and Aclida_Cli_Config (constants), and the body has no with clause. Reviewer checklist item: workflow/epull/plan.md, section Reviewer checklist. |
| `llr_1_cmd.51` | implemented | human decision 2026-11-09 (FIXED-9: bounded failure text): the bound is a named constant (MAX_FAILURE_TEXT_LENGTH = 65 536 characters of String_Type, MAX_REPORTED_TEXTS_LENGTH = 262 144 for the dedupe key); Failure_Text is a predicated subtype, so GNATprove proves the bound at every write; no SPARK_Mode Off island, no fixed buffer, no pragma Assume. Truncation is total (never an error, AoRTE). Pins: Aclida_Failure_Text_Bound_Tests (ADR-0042 amendment 2026-11-09). |
| `llr_1_cmd.52` | implemented | ADR-0043 D4 (KI-037, T3-10): targeted public queries on the root command replace the by-value Get_Registry, which D5 removes; Root_Command.Internal stays the private copy-out seam. Lot L5 of T3-8. |
| `llr_1_cmd.53` | implemented | KI-048 P7d-L1 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the recorded-text bookkeeping of a rejection (Apply_Set_Error, execution_machine.adb 38) is a machine-level design fact; llr_1_cmd.22 states the text rule at Run level only. |
| `llr_1_cmd.54` | implemented | KI-048 P7d-L1 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the driver gives the handler no continuation, so this case is reached only through the machine's contract (Is_Live holds for the running handler frame); execution_machine.adb 404. |
| `llr_1_cmd.55` | implemented | KI-048 P7d-L1 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the In_Hook operand of the machine's Failure_Frozen (execution_machine.ads 116) mirrors Aclida.CLI.Context.Failure_Frozen; llr_1_cmd.22 states the hook freeze at Run level only. |
| `llr_1_cmd.56` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the version output is stated exactly here; llr_1_cmd.10 names no text, and the version requests are root-only (llr_1_cmd.58). |
| `llr_1_cmd.57` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the text of the version output without a version, the counterpart of llr_1_cmd.56. |
| `llr_1_cmd.58` | implemented | KI-048 P7d-L2 (human decision 2026-11-22): version requests are root-only; on a sub-command they are unknown options. Implemented in KI-048 P7e-12 (early-exit mask, parser classification, Step 7.5 clause, did-you-mean candidates; study section C.1). |
| `llr_1_cmd.59` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the version request of a bundled short spelling is answered on the Run_Core path (root_command.adb 7906-7925), which llr_1_cmd.56 and .57 do not name; llr_8_parse.21 is review-only. |
| `llr_1_cmd.60` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the null-handler branch of the Add_Subcommand overload with a Handler parameter (root_command.adb 2047) has no LLR; the outcome of the handler-less sub-command itself is llr_13_help_topics.9. |
| `llr_1_cmd.61` | retired | human 2026-11-24 D-l: Get_Engine removed (returned the engine by value); 2026-11-25 retired status instead of deletion |
| `llr_1_cmd.62` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): the context overload (root_command.adb 3124) is public and delegates to the path overload; no LLR names it. |
| `llr_1_cmd.63` | implemented | human decision 2026-11-24, P7e-2b (command graph closed, clap/cobra): one operation owns the attachment of a command. Add_Command leaves the public API (a command is never registered without a parent except the root), Set_Parent is removed, and Initialize_Root creates the root. The dumper's cycle guard and path cap rest on this statement (llr_21_command_ir_json_dump.5, .24). |
| `llr_1_cmd.64` | implemented | human decision 2026-11-24, P7e-2b: the depth cap of the walk gave a false negative beyond 16 levels. The walk terminates because a parent's ID is always lower than its child's (llr_1_cmd.63). |
| `llr_1_cmd.65` | implemented | human decision 2026-11-24, D-j and Q7 (validate and return a Result at the public entry points of Off units): the root command cannot be a topic. Set_Mode returns an error result for Mode_Topic instead of storing it; the dispatch branch that handled a root topic is removed, the root never reaches it. The Pre form decided earlier is superseded. |
| `llr_20_shell.51` | implemented | human decision 2026-11-03: developer-data contracts for shell completion — the names, aliases, display name, usage example and application name are developer-provided, so bounding them lets GNATprove show the concatenations of the install instructions and of the collision message free of run-time errors. Verified by test; the class-wide contracts are discharged by GNATprove, but the trace chain's PROOF layer anchors only plain Post aspects, not Post'Class. |
| `llr_20_shell.52` | implemented | human decision 2026-11-03: developer-data contracts for shell completion — the number of registered backends is developer-provided and now bounded, which is what lets Register append to the formal vector without a precondition on the caller. |
| `llr_20_shell.53` | implemented | human decision 2026-11-03: developer-data contracts for shell completion — Name is no longer abstract and defaults to the empty name, so an empty name or alias must be refused or it would match the empty selector value and list an empty candidate. |
| `llr_20_shell.54` | implemented | human decision 2026-11-06: providers get the same exception policy as every other callback (ADR-0042 § 3, layer 7). The dispatch is the Off boundary B-CB-1. The check covers the provider operations the registry path invokes. The serializer of the __dump-registry run path is llr_20_shell.60 and llr_21.26. The provider's effects on the run are discarded: the binding applies nothing from a call that raised, and the provider receives neither the context nor the diagnostics. |
| `llr_20_shell.55` | implemented | human decision 2026-11-06: the shortcut provider follows the value-provider rule of llr_20_shell.54. The run path uses the same catching dispatch as the public Bind_Shortcuts, which reports the raise as an outcome (llr_20_shell.58). |
| `llr_20_shell.56` | implemented | human decision 2026-11-06: first failure wins, as llr_3_hooks.18 and llr_1_cmd.24 state for hooks, middleware and handlers. A provider raise after a provider Failed result keeps the usage exit code of that failure. |
| `llr_20_shell.57` | implemented | human decision 2026-11-06: the finalizers observe a raised provider as they observe a raised hook (llr_3_hooks.18, ADR-0042 layer 5). No later hook of the same point runs after the raise: the run ends at the raise. |
| `llr_20_shell.58` | implemented | human decision 2026-11-06: errors as values everywhere (ADR-0041 spirit). The public Bind_Shortcuts is called by user code before Run (examples/command-shortcuts) and by tests; it returns the outcome, so that no caller has to catch an exception. The outcome is a new out parameter; the expansion is the same as before when no raise occurs. |
| `llr_20_shell.59` | implemented | human decision 2026-11-06: errors as values everywhere (ADR-0041 spirit). The registration reports through its outcome parameter, as Bind_Shortcuts does. A raising provider is not registered; the failure result names the raise, and the outcome holds the exception name and message. |
| `llr_20_shell.60` | implemented | human decision 2026-11-06: the dump outcome of llr_21.26 is reported inside Run as the callback-error outcome, first failure wins, and the On_Finalize hooks observe it. On a root with application subcommands the dump runs in the handler frame; its raise is then reported as the handler error with exit code 3 (the handler frame, llr_1_cmd.24). |
| `llr_20_shell.61` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): llr_20_shell.19 records a Failed provider's error and is review-only; the exit code and the handler outcome of a Failed shortcut without a raise are stated here (root_command.adb 7345-7351). |
| `llr_21_command_ir_json_dump.26` | implemented | human decision 2026-11-06: errors as values everywhere (ADR-0041 spirit). The three public APIs outside Run (Serialize_To_JSON, Bind_Shortcuts, Register_Shortcut_Provider) report a provider exception as a value, not by propagation. Every provider call of the serializer goes through the Callbacks dispatch (boundary B-CB-1, docs/proof/boundaries.md). The document is discarded on a raise. The emitter state and the provider outcome belong to one call: the serializer declares them inside Serialize_To_JSON, so no package-level variable is shared between calls or between a call and a call nested in a provider. |
| `llr_21_command_ir_json_dump.27` | implemented | human 2026-11-24 : Q7 extended to Add_Dump_Arg. The owner of a feed entry is looked up in the registry when the document is walked (Command_Path); an owner past the end of the registry is therefore refused at the feed, not at the walk, and the walk's step guard on the registry bound becomes dead. The failure is a value (Aclida.Results, procedure form Status : out, as the shell backend registry), not a precondition, because the feed is a public entry point of an Off unit. human 2026-11-25 P7e-2b: the owner must be a command of the tree the dump walks, the subtree of the dump's Root_Id (a registered command outside it is refused too, the failure naming it), so that Command_Path stops at Root_Id with one decision and the path is below the dump's root, as llr_21.23 and .24 state. The production feed reads its owners from the registry of the root it dumps and is handed to the grouped request (llr_21.29; no result, no branch): an unregistered owner cannot reach it because the per-command Add_* require a registered command (llr_8_parse.43, human 2026-11-24). human 2026-11-25 P7e-3: the private child Aclida.CLI.Dump_Feed is removed with Dump_Input going private; the checked builders keep their owner rule in the package body. |
| `llr_21_command_ir_json_dump.28` | implemented | human 2026-11-25 P7e-3: the owner rule of llr_21.27 applies to registered hooks too (Add_Dump_Hook, Status : out Feed_Result, failure naming the owner, nothing added). The production hooks reach the dump through the grouped request (llr_21.29), their owners read from the registry of the root it dumps. |
| `llr_21_command_ir_json_dump.29` | implemented | human 2026-11-25 P7e-3: Dump_Input is private; the grouped record Dump_Options (settings, captured handles, hooks) is the single public entry of the feed constructor, an explicit exception to Q11 limited to this entry (as Q1 and Set_Name).  Orchestrator 2026-11-25 (after the review): the owner rule Is_Dump_Owner is a public query, and the constructor's precondition checks every owner of its captured handles and hooks against it (this entry only, under the same exception); the checked builders keep the owner rule of llr_21.27 and llr_21.28.  Verified by the refusal tests of the command serialization suite (Test_Dump_Options_Refuses_Owner_Outside_Tree) and the constructor tests. |
| `llr_2_cmd_prerequisites.7` | implemented | synthesized: Track 2 review remediation, human answer A7 (N1 / opus:F19, "error-shape story ... like W1-RD") — the flat evaluation record carried a failure index and message on success too.  The discriminated shape and the guarded accessors make the wrong read unrepresentable; the observable outcomes and messages are unchanged. |
| `llr_2_cmd_prerequisites.8` | implemented | synthesized: Track 2 review remediation, human answer A7 (N6 / opus:F24) — the vector equality compared only the kind and the failure message, so two different file prerequisites were reported equal. Full-payload comparison restores the container's expected semantics. |
| `llr_2_cmd_prerequisites.9` | implemented | ADR-0042 (callback carriers, documented Off boundary; supersedes ADR-0040): the handle is a private type whose full view is the access value, held in an Off private part, so the predicate's profile is not in any SPARK record. Callers still write Foo'Access; a null predicate no longer compiles. No table, index or package-level state remains. Registration lives in the child Aclida.CLI.Prerequisites.Predicates, so the parent Prerequisites does not depend on the callbacks (ADR-0042, layer 1). |
| `llr_2_cmd_prerequisites.10` | implemented | ADR-0042 (callback carriers, documented Off boundary; supersedes ADR-0040): a predicate is user code, so its exception is caught at the dispatch boundary (B-CB-1) and reported as the Callback_Raised outcome. It is never folded into a failed prerequisite. The Exec_Callback_Error status carries Exit_Internal (3), is reported with the diagnostic code callback-error (not handler-error), and the handler does not run. human decision 2026-11-06: the raise is recorded in the run's context as the callback-error outcome, before the later hooks and the finalizers run, so they observe the error state, its message and exit code 3 (first failure wins: a run that already failed or exited non-zero keeps its code). human decision 2026-11-07: a raising predicate is a raise, as a middleware raise is (llr_1_cmd.22). The pre hooks and the handler-stage middleware do not run; the post-handler hooks and the finalizers do, and observe the callback error. Before, the run returned at the predicate without the post-handler hooks. |
| `llr_36_reflow_ansi.8` | implemented | synthesized: pass-1 contradiction K12, human answer A1 Q-R3 (b); the introducers and terminators are those of llr_28_style_ansi.3 and llr_28_style_ansi.4; promoted from llr_36_reflow_ansi_backlog.1 after the merge of fix/ci-green-code-findings (16a53e1), questions.md A3 |
| `llr_39_nfr.7` | implemented | added: aclida_cli exports -gnat2022 through its Alire [environment] ADAFLAGS, which Alire merges into the solution build (human decision 2026-10-27, W5-Q5) |
| `llr_39_nfr.8` | implemented | added: human-approved CI fix 2026-10-29, split from the single transport statement. 141 is the status a C program killed by SIGPIPE leaves in PIPESTATUS[0], so `prog / head -1` behaves as users expect; a run that already reported an error keeps its own status, because only a successful outcome becomes 141. |
| `llr_39_nfr.9` | implemented | added: human-approved CI fix 2026-10-29. A redirected stdout can be a regular file (`app > out.json`), so ENOSPC, EIO or EBADF must not be mistaken for a lost reader: they are reported (`cannot write to 'standard output': No space left on device`) and the output is never silently truncated. A run that already failed keeps its more precise status; the diagnostic still names the transport failure. When stderr is the failed stream there is nowhere to print, so the status is the whole report (review finding: `app 2>&-`). |
| `llr_39_nfr.10` | implemented | added: human-approved CI fix 2026-10-29. `errno` is a macro over __errno_location() (glibc) and __error() (macOS), so an Ada import of the variable would be wrong on one of them; a C function is the portable form. Reading it AFTER the Ada exception handler runs was rejected in review: exception unwinding is not specified to preserve errno, and separate calls let strerror clobber the number, so a stale EPIPE could silence ENOSPC. The write and the capture share one call. Keeping it on the C side also keeps GNAT.* and System.OS_* out of the Ada sources (llr_39_nfr.1). |
| `llr_39_nfr.11` | implemented | T3-11 H.Q10, 2026-11-17: the post-report sink check of study section 3.3 step 7; non-recursive, so a report cannot start a loop of reports and checks. Implemented by the T3-11 lot 4 post-report check; traced by the run tests of lot 6 (--@covers). |
| `llr_3_hooks.14` | implemented | synthesized: Track 1 pass-3 gate, human answer A3 (b), source CONOPS §4.2 (usage errors are distinguished from other failures; the embedder declares the status vocabulary, plain or sysexits). A hook rejection is not a usage error of the declared interface. Track 2 ruling: 78 (EX_CONFIG) under Style_Sysexits, 4 (Exit_Hook_Rejected) under the other styles; promoted from llr_3_hooks_backlog.2. Track 2 A8 (Q11-a): every terminating rejection prints a diagnostic, so the hook-rejection exit status is never reached silently. Release-prep batch (human, 2026-10-14), W5-Q3: the text said the status is "drawn from the sysexits(3) vocabulary (EX_CONFIG or EX_SOFTWARE class)" under every style, which contradicted the ruling above and the code (4 under the plain styles); the wording now states the implemented per-style status.  Behaviour unchanged. human decision 2026-11-07 (first failure wins): a rejection after a failure already recorded keeps that failure's status; the Lifecycle dispatch reports it as Outcome_Rejected_After_Failure, and the rejection's text follows the recorded message after "; ". A rejection with no earlier failure is unchanged. |
| `llr_3_hooks.15` | implemented | synthesized: Track 2 review remediation, human answer A7 (N6 / opus:F24), superseded by the closed registry (human decision Q8 (a), 2026-11-24; workflow/track2-p7e/study.md §B.2.1, design E, P7e-4a). Hooks_Equal and the public Hook_Entry and Hook_Vectors are removed: a private entry cannot hold an empty payload and no caller compared entries.  The claim that two procedures at the same priority, command and point stay distinct is tested by Test_Hook_Registration_Order_Tiebreaking and Test_Global_Registration_Needs_Point_And_Unscoped. |
| `llr_3_hooks.16` | implemented | synthesized: Track 2 release-prep batch (human, 2026-10-14), FG-6 / RRA3-F1 — the W2-RA2 fix (Q11-b / T5, A8) added the total-capacity term to the six Execution registration preconditions and both terms to the two Root_Command ones, but no statement stated them and the total-capacity test also passed on the baseline (the inner Register_Hook_In_Vector precondition already raised).  The test now checks, for each of the eight subprograms and each term, that the failed precondition is the public one (its spec file in the assertion message). |
| `llr_3_hooks.17` | implemented | ADR-0042, layer 2 (2026-11-05): hook registration carries the handle of the hook procedure instead of the access value, the amendment's first choice for hooks.  The result and context types are declared in Aclida.CLI.Hook_Types, so that the handle packages do not depend on the registry.  Removes the twelve Hooks_Equal access-equality findings (M2) of the layer 1 audit. |
| `llr_3_hooks.18` | implemented | human decision 2026-11-05, ADR-0042 §3 applied to hooks: the predicate exception policy applies to every hook kind (named, legacy pre and post, On_Finalize, error hooks).  The dispatch is the Off boundary B-CB-1.  The message keeps the exception name and text.  Ordering (first failure wins): a raising hook makes a run that would otherwise exit 0 exit 3; a run that already failed keeps its exit code, and the hook failure is still reported on standard error.  The hook and handler exit codes of earlier failures are unchanged.  A raising hook's own effects on the exit code and the error state are discarded (the state is restored to its value before that hook ran), so a hook cannot replace the code of the run by setting one and then raising. human decision 2026-11-06: the raised hook (every hook kind) is recorded in the run's context as the callback-error outcome before any later hook and the finalizers run: error state and message, and exit code 3 only when the run had no failure and exit code 0 (first failure wins, llr_1_cmd.22, llr_1_cmd.24). A later hook of the same point does not run after the raise (the point returns at the raise). On_Initialize has no later observer: the run returns Exit_Internal and no finalizer runs. On_Finalize has no later observer. human decision 2026-11-23 (KI-048 P7d-2j): the raised hook is reported as callback-error with exit 3 only when the run has not already failed; when it has, the first failure keeps its status, message and exit code (llr_1_cmd.22) and the raised hook is still reported on standard error. The exit code and error state restore rule above applies to that case. |
| `llr_40_typed_booleans.1` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases.; A3 (human, 2026-11-30): option 1 — new public opt-in generic child Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms, instantiated by Booleans; requirements and tests unchanged (A1 applied as is). |
| `llr_40_typed_booleans.2` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases. |
| `llr_40_typed_booleans.3` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases. |
| `llr_40_typed_booleans.4` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases. |
| `llr_40_typed_booleans.5` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases; D3 (orchestrator, 2026-11-30): effective set per surface follows the enumeration convention — the rejection diagnostic includes registered aliases; help, completion and acceptedValues list true/false and the enabled built-in pairs only; aliases serialize in x-aclida-type.values (llr_21_command_ir_json_dump.22). |
| `llr_40_typed_booleans.6` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases; D3 (orchestrator, 2026-11-30): effective set per surface follows the enumeration convention — the rejection diagnostic includes registered aliases; help, completion and acceptedValues list true/false and the enabled built-in pairs only; aliases serialize in x-aclida-type.values (llr_21_command_ir_json_dump.22); D4 (orchestrator, 2026-11-30): Boolean help uses the enumeration help form; the llr_12_help.5 bracket example is stale versus the code and is tracked separately. |
| `llr_40_typed_booleans.7` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases; D3 (orchestrator, 2026-11-30): effective set per surface follows the enumeration convention — the rejection diagnostic includes registered aliases; help, completion and acceptedValues list true/false and the enabled built-in pairs only; aliases serialize in x-aclida-type.values (llr_21_command_ir_json_dump.22). |
| `llr_40_typed_booleans.8` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases; D3 (orchestrator, 2026-11-30): effective set per surface follows the enumeration convention — the rejection diagnostic includes registered aliases; help, completion and acceptedValues list true/false and the enabled built-in pairs only; aliases serialize in x-aclida-type.values (llr_21_command_ir_json_dump.22). |
| `llr_40_typed_booleans.9` | approved | A1 (human, 2026-11-30, lot 3 sub-lot 3-B): Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases. |
| `llr_4_handler_captured_arg_access.6` | implemented | synthesized: ADR-0043 D1, D9, D15 (per-occurrence state of the handle; no legacy UID) |
| `llr_4_handler_captured_arg_access.7` | implemented | synthesized: ADR-0043 D17 (an absent flag takes the Default source; a flag always has a declared default, so no flag stays Unset by absence alone; the interpretation of 'declared default' is recorded in the study) |
| `llr_7_exit_codes.16` | implemented | synthesized: Track 2 review remediation, human answer A1 (2) — reserve the framework-class codes so an application declaration can no longer shadow them (RR0-F1 and UC-F1). Follow-up human answer A3 (R0-3, RR02-F1/F3): after resolution the resolved leaf command's installed style selects the framework's usage and hook-rejection codes (the root's before resolution; no inheritance), and a full table reports Rejected_Capacity instead of violating the declaration procedure's contract. 70 (EX_SOFTWARE) is not emitted by the framework (internal errors stay 3) and therefore stays declarable. |
| `llr_7_exit_codes.17` | implemented | D-n (workflow/track2-p7e/study.md § 0.2): the message clause above, one U+FFFD per ill-formed sequence, decoded by the anystrings replacement decoder. amended: human decision 2026-11-03, ADR-0041 — value conversion reports failure as a result, so no ``Constraint_Error`` is expected at ``Run_Core``; every exception is a defect and is printed with its identity and propagates (the previous Track 2 A1 narrowing, which kept a ``Constraint_Error`` branch for the X3 channel, is withdrawn). human decision 2026-11-24 (study § B.5): the occurrence is saved before the internal-error diagnostic and re-raised even when writing it raises; the public trigger is a probe argument whose Is_Sensitive raises (consulted by every diagnostic completion), 2026-11-26; test Test_Primary_Write_Failure_Keeps_Original. human decision 2026-11-05, ADR-0042 §3 applied to hooks: a hook exception is caught at the dispatch boundary (llr_3_hooks.18), so this rule covers the framework's own defects only. human decision 2026-11-05, ADR-0042 §3 applied to the handler (layer 4): a handler exception is caught at the dispatch boundary (llr_1_cmd.24); with the middleware and hook exceptions, this rule covers the framework's defects and the exceptions of user code outside the boundary (for example a translation callback), which still re-raise. T3-6c 2026-11-13: validator exceptions follow ADR-0042 § 3, human decision (llr_9_val.33): a validator exception is caught at its dispatch boundary and does not reach this rule; item 17 text corrected to match. |
| `llr_7_exit_codes.18` | implemented | T3-6c 2026-11-13 (Terra review P1-b, P1-c): the first error diagnostic decides the exit code; validator and provider raises keep 3 |
| `llr_7_exit_codes.19` | implemented | T3-6c 2026-11-13: help/version output keeps first-failure precedence, human decision. T3-6c 2026-11-13: a rejecting or raising post-parse hook does not suppress help/version output; first failure wins, human decision. T3-6c 2026-11-14: per-run saturating recording counter; binding errors render as one block placed at its first number, human decision. T3-6c 2026-11-14: Start_Run, Restore_Reported and the counter are framework-only (private child Aclida.CLI.Recording); recording numbers cannot be forged or replayed by clients |
| `llr_7_exit_codes.20` | implemented | human decision 2026-11-24 (study § B.5): the drain of the translator records has no handler on a normal return and is protected on an exceptional exit (test Test_Drain_Failure_Keeps_Primary, Test_Normal_Return_Drain_Failure_Propagates); public trigger: the probe argument's Is_Sensitive, 2026-11-26. T3-11 H.Q1, H.Q3, H.Q9, H.Q10, 2026-11-17: translator failure is a numbered callback-error with exit 3, decided by number; parse and validation numbers reserved before their text; emission-order writing of the report, no buffering. Implemented by the T3-11 lot 4 run lifecycle; traced by the run tests of lot 6 (--@covers). Lot 2, 2026-11-20: binding and handler failures carry their reserved number (Recording.Set_Sequence); the seam is armed after Recording.Start_Run. |
| `llr_8_parse.50` | implemented | W1 triage B1-B3 / ruling R-1: a capacity overflow is a defined, checked usage error (lexer Status_Error, parser Error_Too_Many_Arguments), never a run-time error |
| `llr_8_parse.51` | implemented | W1 triage B8 / ruling R-2 / A1 (4): a flag given an attached value is a usage error, not boolean syntax; --name=value stays valid for options declared with a value |
| `llr_8_parse.52` | implemented | Track 2 release-prep batch (human, 2026-10-14), FG-5 / R2c-F F-004: the in-run help dispatch (root_command Step 7.5) already precedes the surplus-positional, repeated-occurrence and argument-validation steps; this statement makes that user-visible precedence test-verified (Test_AC11_Help_Wins_Over_Repeat, Test_Req_AC7_Help_Wins) |
| `llr_8_parse.53` | implemented | Human decision 2026-11-03 (AoRTE defect, options_demo past 64 option occurrences): keep the capacities bounded and configurable, check before every bounded append so that overflow is a clean usage error and the Add_Option precondition holds by construction (Max_Options is the vector capacity; machine proof of the call site pending KI-039/T3-3); the report follows the help dispatch, so --help wins (llr_8_parse.52); unbounded containers come with T3-3 (KI-045) |
| `llr_8_parse.54` | implemented | Human decision 2026-11-03: a capacity is never bounded silently; Split_By_Delimiter is the public splitting API and its fixed-capacity Value_List now carries an explicit Truncated indicator (KI-045) |
| `llr_8_parse.55` | implemented | T3-6a 2026-11-13: quoted token bounded at 4096 characters like FIXED-9, human decision |
| `llr_8_parse.56` | implemented | KI-048 D-k (human decision 2026-11-23, study section 0.1, as cobra): an empty first word after a command with sub-commands is an unknown command, not a silent run; the existing unknown-command msgid is reused, no new message |
| `llr_9_val.27` | implemented | human decision 2026-10-31: Long_Long_Float proof is platform-dependent (x87 80-bit on x86_64, GNATprove float model does not cover it); the conversion API exposes Float and Long_Float only |
| `llr_9_val.28` | implemented | human decision 2026-11-01: route all conversions through Radix_Literals.Parse_Exact; conversions never raise on caller data |
| `llr_9_val.29` | implemented | human decision 2026-11-01: route all conversions through Radix_Literals.Parse_Exact; conversions never raise on caller data. Scoped to floating point on 2026-11-01 (review of e892e56): the fixed-point rounding rule is llr_9_val.30 |
| `llr_9_val.30` | implemented | human decision 2026-11-01: route all conversions through Radix_Literals.Parse_Exact; conversions never raise on caller data. The fixed-point rule is the one GNAT's Big_Reals.Fixed_Conversions already applied (ties away from zero), kept when the path moved to bounded Big_Integer arithmetic (review of e892e56) |
| `llr_9_val.31` | implemented | human decision 2026-11-01: conversions never raise on caller data (Big_Integer capacity is 6,432 bits, KI-043); a literal the bounded arithmetic cannot convert is reported honestly, not as a malformed numeral (review of e892e56) |
| `llr_9_val.32` | implemented | human decision 2026-11-03, ADR-0041: value conversion reports failure as a result; this extends the 2026-11-01 no-raise rule from Radix_Literals to every constrained family and to the primitive Add_Value_From_String |
| `llr_9_val.33` | implemented | human decision 2026-11-03, ADR-0041: user validators return a result and never raise to reject a value; an escaping exception propagates (no catch-all at the validation, conversion or Off-package boundary); traced to CONOPS §7.1. T3-6c 2026-11-13: validator exceptions follow ADR-0042 § 3, human decision. T3-6c 2026-11-13: a raising validator fails closed and is reported as callback-error, exit 3, human decision. T3-6c 2026-11-13 (review): Record_Validator_Outcome is private to Aclida.CLI.Arguments, Validate records the outcome and the typed families only override Check_Validators; name and redaction in the diagnostic, human decision |
| `llr_9_val.34` | implemented | KI-048 P7d-L1 (human, 2026-11-23): the typed-constraint guard in Try_Get_Value (typed_constraints.adb 49-51) is reached through the public presence callback of Condition_Interface, a caller-supplied input; the guard is the Off-boundary check for that input; r2: the conversion-failed callback is read first (Evaluate_Outcome only, the Boolean Evaluate has none), so a reported failure gives Condition_Unknown, consistent with llr_9_val.17. |
| `llr_9_val.35` | implemented | KI-048 P7d-L2 (human decision 2026-11-22: write LLRs for reachable no-LLR rows): llr_9_val.16 says a warning rule is non-blocking, not what a run with a warning and an error ends with; the error decides the exit code (root_command.adb 6853-6863). |
| `llr_9_val.36` | implemented | human decision 2026-11-24 P7e-1b (closed Description, r12 arity per operation, r13 closed list): the constructors take the operands of their operator only; Negate, Conjoin and Disjoin take descriptions built earlier, so a composite cannot reference a child that does not exist; the default value is unknown |
| `llr_9_val.37` | implemented | D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md): new requirement, the contract of the primitive Explain (one evaluation, witnesses of the outcome, default body) |
| `hlr_13_nfr_backlog.1` | approved | umbrella: groups NFR-PERF-001, NFR-PERF-002, NFR-PERF-003 |
| `hlr_13_nfr_backlog.2` | approved | umbrella: groups NFR-COMPAT-003 (NFR-COMPAT-004 retired in pass-3: no measurable embedded target, see legacy_dispositions.yaml) |
| `hlr_13_nfr_backlog.3` | approved | umbrella: groups NFR-QUAL-001, NFR-QUAL-002, NFR-QUAL-004 (NFR-QUAL-003 retired in pass-3: zero CVEs is not a software property, see legacy_dispositions.yaml) |
| `hlr_13_nfr_backlog.4` | draft | umbrella: groups NFR-SPARK-001, NFR-SPARK-002 |
| `hlr_1_cli_commands_backlog.1` | approved | synthesized: human decision 2026-11-29, KI-051 K0 Q-B (CONOPS 1.4 accepted); umbrella of the root lifecycle LLRs of ADR-0044 (§ 1, § 2); becomes hlr_1_cli_commands.10 in K3 |
| `hlr_9_docgen_man_backlog.1` | approved | umbrella: groups FUNC-MAN-022, FUNC-MAN-023, FUNC-MAN-027 |
| `llr_1_cmd_backlog.1` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (direction D, limited owning root); ADR-0044 § 1. Parent moved from hlr_1_cli_commands.1 to the lifecycle umbrella (human decision 2026-11-29, KI-051 K0 Q-B; review K0 r1 F1). Planned K3. |
| `llr_1_cmd_backlog.2` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (heap-backed bounded structures, named capacity precondition at every mutator, study § 4 and review F-004); ADR-0044 § 3. Planned K2 (arena), K4 (declarations). |
| `llr_1_cmd_backlog.3` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13; single-task constraint of study § 2 (review C10); ADR-0044 § 1. Planned K2, K3. |
| `llr_1_cmd_backlog.4` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 Q3 (a): E-pull as ADR-0042 writes it, B-CB-1 amended, B-CB-2 unchanged; ADR-0044 § 6, ADR-0042 amendment 2026-11-29. Planned K4. |
| `llr_1_cmd_backlog.5` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (direction D, total Destroy, review C8) and human decision 2026-11-29, KI-051 K0 Q-B (CONOPS 1.4); ADR-0044 § 1. Planned K3 (root, arena, bindings), K5 (rule trees). |
| `llr_1_cmd_backlog.6` | approved | synthesized: human decision 2026-11-29, KI-051 K0 Q-A (pull entry point, clap / picocli parseArgs style, sub-lot K4c); ADR-0044 § 7. Placed under hlr_1_cli_commands.3, the execution umbrella, because no HLR covers a pull dispatch; that umbrella says the framework invokes the handler, so K4c rewords it to cover both dispatch modes. |
| `llr_4_handler_captured_arg_access_backlog.1` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (study § 2 freshness, review F-001); ADR-0044 § 2. Parent: the lifecycle umbrella (human decision 2026-11-29, KI-051 K0 Q-B). Planned K2. |
| `llr_4_handler_captured_arg_access_backlog.2` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (exhaustion is a contract, never a wrap; study § 2, review F-001); ADR-0044 § 2. Parent: the lifecycle umbrella (human decision 2026-11-29, KI-051 K0 Q-B). Planned K2 (issuer), K3 (Initialize). |
| `llr_4_handler_captured_arg_access_backlog.3` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (study § 2 membership and frames); ADR-0044 § 3, § 4. Planned K2, K4. |
| `llr_4_handler_captured_arg_access_backlog.4` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 Q6 (b) (precondition, documented semantics without assertions); ADR-0044 § 4. Planned K2 (membership), K4 (every handle operation). |
| `llr_4_handler_captured_arg_access_backlog.5` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 Q6 (b) (public non-ghost Owns next to the precondition); ADR-0044 § 4. Planned K2, K4. |
| `llr_4_handler_captured_arg_access_backlog.6` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (study § 1.2, § 3.2: values in the slot, read through Values); ADR-0044 § 3, § 4; ADR-0043 amendment 2026-11-29. Planned K2 (value state), K4 (reads). |
| `llr_4_handler_captured_arg_access_backlog.7` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 Q5 (both forms, commander.js style: a reusable specification value plus Add, and in-place shortcuts; prototype first); ADR-0044 § 5. Planned K4. |
| `llr_4_handler_captured_arg_access_backlog.8` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 Q3 (a) (Bind with Env by value and the Pre of the access-to-subprogram, review C2); ADR-0044 § 6. Planned K4. |
| `llr_4_handler_captured_arg_access_backlog.9` | approved | synthesized: human decision 2026-11-29, KI-051 K0 Q-B (CONOPS 1.4: handles obtained before a destruction or a re-initialization fail Owns); ADR-0044 § 2, § 4. Planned K3. |
| `llr_5_validation_callback_arg_ref_backlog.1` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (study § 1.3, K5 owned rule trees with index leaves); ADR-0044 § 6. Planned K5. |
| `llr_6_execution_context_narrow_backlog.1` | approved | synthesized: human decision 2026-11-28, KI-051 study § 13 (study § 1.3, review C1: Values is a separate in parameter); ADR-0044 § 6. Planned K4. |
