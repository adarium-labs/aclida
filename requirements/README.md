# Requirements corpus

The source of truth for what Aclida must do. EARS-constrained YAML, checked by
the requirements engine under `engine/requirements` (format:
`engine/requirements/docs/README.md`; rules RS.1–RS.5: `docs/rules.md`; EARS
grammar: `docs/ears.md`; worked examples: `docs/examples/`). The chain
`conops.md → HLR → LLR → code / tests / proofs` is `trace_chain.yaml`.

```
requirements/
├── trace_chain.yaml           # the layers `reqs trace` checks
├── trace_waivers.yaml         # CONOPS leaves no traced HLR realizes, with reasons
├── signoffs.yaml              # HUMAN ONLY: recorded review of CONOPS, waivers, derived
├── legacy_dispositions.yaml   # StrictDoc UIDs that became no statement (absorbed, …)
├── hlr/  llr/                 # implemented requirements: in the trace chain
└── backlog/hlr/  backlog/llr/ # approved / draft requirements: validated, not traced
```

## Layers

- **CONOPS** — `requirements/conops.md`, leaves `N.M`, cited as `CONOPS §N.M`.
- **HLR** (`hlr_*.yaml`) — externally observable behavior, one container per
  domain. Every statement carries `source:` with at least one `CONOPS §N.M`
  (secondary refs such as `ADR-0012` or `arc42 §01` may follow; the engine
  ignores refs that are not CONOPS leaves). `derived: true` needs a human
  sign-off: avoid it; if no leaf fits, ask (see *Escalation*). A feature
  whose behavior no leaf covers follows the CONOPS-coverage rule of
  `engine/workflow/tasks/hlr.md`: a human extends the CONOPS before the HLR
  is written.
- **LLR** (`llr_*.yaml`) — the mechanism and the API: one container per
  legacy StrictDoc document. Every statement carries `parent_req:` (full HLR
  statement ids), `verification:` and `implemented_by:` (fully qualified
  package or subprogram names, as the source spells them; case-insensitive
  match against the code inventory).
- **TEST / CODE / PROOF / STATIC** — read from the `ada_tracer` inventories
  (`gmake inventories`). Test routines cite the LLR they verify with a
  `--@covers <id>` comment as the first editable line of the body; proof and
  compile-time checks carry the same tag on the line above the aspect or
  pragma.

## Backlog

A requirement whose audited status is `approved` or `draft` has nothing to
trace to. It lives in `backlog/hlr/` or `backlog/llr/`, in a container whose
stem ends in `_backlog` (stems are unique across the whole corpus), passes the
same schema and EARS checks, and is left out of `trace_chain.yaml`. A CONOPS
leaf realized only by backlog statements is waived in `trace_waivers.yaml`
with the reason `backlog: <statement ids>`. When a backlog statement is
implemented, it moves to the traced container (new id; its `meta.legacy`
keeps the lineage) and the tests cite the new id.

## `meta` vocabulary (Aclida extension, `engine/ACLIDA-CHANGES.md`)

| Key | Where | Values |
|---|---|---|
| `legacy` | statement | list of StrictDoc UIDs this statement migrates (`[REQ-EXIT-002]`); omitted only with `origin: synthesized` |
| `legacy_file` | container | the StrictDoc document the container migrates |
| `priority` | statement | `must` / `should` / `could` / `wont` (MoSCoW, lower case) |
| `status` | statement | `implemented` / `approved` / `draft` — audited, never copied (see below); `retired` — withdrawn, needs `decision` (see below) |
| `decision` | statement | why a split, a merge or a synthesized statement exists; mandatory in those three cases |
| `origin` | statement | `synthesized` for an umbrella statement with no legacy UID |
| `legacy_parent` | statement | informational: the legacy `RELATIONS: Parent` UID(s) of the requirement this LLR statement migrates |
| `status_note` | statement | free text; starts with `undetermined:` when the audit could not settle the status |

### Retired statements

A statement withdrawn from the corpus stays in its container with
`meta.status: retired` and a `meta.decision` (the reason, and the date). The
number is kept: the description keys stay contiguous (`E-DESCKEY`), and no
other statement is renumbered. A retired statement is:

- not a node of the trace: no check requires it to be covered, verified or
  implemented (`W/E-TRACE-UNCOVERED`, `E-TRACE-UNVERIFIED`,
  `E-TRACE-UNSELECTED`, `W/E-UNIMPLEMENTED`, `W/E-UNVERIFIED` are not raised);
- not implemented: its `implemented_by` refs are not read;
- not coverable: a test whose `--@covers` names it fails with
  `E-TRACE-RETIRED`, because a withdrawn requirement cannot be verified;
- still a well-formed statement: its `parent_req` and text are checked as for
  any other, and `E-RETIRED-DECISION` fires when it names no `meta.decision`.

An HLR left with no live LLR below it is reported as uncovered like any other
node: the withdrawal of its last child is a real gap to decide on.

`tools/migration_check.py` enforces the vocabulary and the lineage (nothing
lost, no unexplained merge or split, no untracked statement) and renders
`docs/requirements-migration-map.md`.

## Migrating a StrictDoc document

1. **Layer each legacy requirement.** Every legacy requirement becomes one or
   more LLR statements — the mechanism and the API, with `verification` and
   `implemented_by` — parents of other legacy requirements included: a
   legacy `RELATIONS: Parent` link is kept on the child as
   `meta.legacy_parent`, never used as a layer boundary (the legacy graph
   chains several levels deep, and a parent promoted to HLR would lose its
   tests and often end up with no LLR child). The HLR layer is a thin set of
   *synthesized* umbrella statements per domain (`origin: synthesized`,
   `decision: "umbrella: groups <UIDs>"`), each phrased as externally
   observable behavior, traced to CONOPS leaves through `source:`, and the
   `parent_req` of at least one LLR statement. Group by capability — a legacy
   umbrella requirement is a natural basis for one HLR's wording — typically
   five to fifteen HLR statements per domain. A legacy UID never sits on an
   HLR statement.
2. **Rewrite in EARS.** One `shall` per statement (RS.3), lead clause an EARS
   keyword or `The <system>` (ubiquitous / `While` / `When` / `If … then`).
   The system is `the framework` for `libs/cli`, `the documentation tool` for
   `libs/docgen`, `the style library` / `the reflow library` for the terminal
   stack. `MUST`/`SHOULD`/`MAY` become `shall` (the MoSCoW weight is
   `meta.priority`). A legacy statement with several `shall`s or several
   independent behaviors is **split**: one statement each, every one with
   `meta.legacy: [<UID>]` and `meta.decision: "split: <why>"`. Two legacy
   requirements that say the same thing are **merged** into one statement
   with both UIDs and a `decision`. Never drop a constraint, a value, a name
   or an example; a code block or a bullet list may stay in `text` after the
   shall-sentence when it enumerates the response. Never use `ears:skip` or
   `rs3:skip`.
3. **Audit the status** against the code, for every resulting statement:
   - `implemented` — the behavior exists in `libs/*/src`: the trace matrix
     (`output/traceability-matrix.csv`: `requirement,status,spec_files,
     impl_files,test_files,coverage`) lists an `impl_files` entry for the
     legacy UID, or `grep -rn "@relation(<UID>)" libs/*/src` hits a body, or
     reading the cited package shows the behavior. A legacy `Implemented` or
     `Verified` status is a claim to verify, not evidence.
   - `approved` — not implemented, legacy status `Approved` or `In Progress`;
     also the fallback when a legacy `Implemented` claim finds no evidence —
     then add `status_note: "undetermined: legacy Implemented, no code or tag found"`.
   - `draft` — not implemented, legacy status `Draft`.
   A split requirement is audited per resulting statement: the implemented
   part goes to the traced container, the rest to the backlog container.
   An HLR is `implemented` when at least one of its LLR children is; an HLR
   whose children are all backlog goes to `backlog/hlr/` (`_backlog` stem).
4. **Fill the LLR trace fields.** `implemented_by`: the packages from the
   matrix's `spec_files`/`impl_files` (`aclida-cli-commands-root_command.ads`
   → `Aclida.CLI.Commands.Root_Command`), plus the subprogram when the
   statement names it. For a backlog statement, the package intended to
   realize it. `verification`: `test` when a test exercises the statement
   (`test_files` or a `--@covers`/`@relation` in `libs/*/tests/src`);
   otherwise, for an implemented statement,
   `- method: review` with `justification: "TEST-GAP: implemented, no
   automated test found"`; for a backlog statement, `test`.
5. **Run the oracles** (below) until clean, then report the counts.

### Container assignment

HLR containers, one per domain:

| Stem | Domain | Legacy documents |
|---|---|---|
| `hlr_1_cli_commands` | command tree, execution, hooks, handles, exit codes | cmd, cmd-prerequisites, hooks, handler-captured-arg-access, validation-callback-arg-ref, execution-context-narrow, exit-codes |
| `hlr_2_cli_parsing` | lexing and parsing | parse |
| `hlr_3_cli_validation` | typed values, constraints | val, constrained-strings, constrained-enumerations |
| `hlr_4_cli_help` | help generation | help, help-topics, doc-facts |
| `hlr_5_cli_diagnostics` | diagnostics, translation | diagnostics, i18n |
| `hlr_6_cli_env_config` | value sources | env, env-prefix-binding, config |
| `hlr_7_cli_shell` | shell completion | shell |
| `hlr_8_cli_ir_dump` | command IR export | command-ir-json-dump |
| `hlr_9_docgen_man` | manual pages | man-pages |
| `hlr_10_docgen_markdown` | Markdown documentation | markdown-docs |
| `hlr_11_style` | styling | style/* |
| `hlr_12_reflow` | text reflow | reflow/* |
| `hlr_13_nfr` | quality attributes | 03-non-functional |
| `hlr_14_terminal` | terminal output composition and capacity | none (synthesized, CONOPS §5.5) |

LLR containers, one per legacy document (`<stem>_backlog` for the
approved/draft part):

| Stem | Legacy document (`docs/requirements/…`) |
|---|---|
| `llr_1_cmd` | `02-functional/cli/cmd.sdoc` |
| `llr_2_cmd_prerequisites` | `02-functional/cli/cmd-prerequisites.sdoc` |
| `llr_3_hooks` | `02-functional/cli/hooks.sdoc` |
| `llr_4_handler_captured_arg_access` | `02-functional/cli/handler-captured-arg-access.sdoc` |
| `llr_5_validation_callback_arg_ref` | `02-functional/cli/validation-callback-arg-ref.sdoc` |
| `llr_6_execution_context_narrow` | `02-functional/cli/execution-context-narrow.sdoc` |
| `llr_7_exit_codes` | `02-functional/cli/exit-codes.sdoc` |
| `llr_8_parse` | `02-functional/cli/parse.sdoc` |
| `llr_9_val` | `02-functional/cli/val.sdoc` |
| `llr_10_constrained_strings` | `02-functional/cli/constrained-strings.sdoc` |
| `llr_11_constrained_enumerations` | `02-functional/cli/constrained-enumerations.sdoc` |
| `llr_12_help` | `02-functional/cli/help.sdoc` |
| `llr_13_help_topics` | `02-functional/cli/help-topics.sdoc` |
| `llr_14_doc_facts` | `02-functional/cli/doc-facts.sdoc` |
| `llr_15_diagnostics` | `02-functional/cli/diagnostics.sdoc` |
| `llr_16_i18n` | `02-functional/cli/i18n.sdoc` |
| `llr_17_env` | `02-functional/cli/env.sdoc` |
| `llr_18_env_prefix_binding` | `02-functional/cli/env-prefix-binding.sdoc` |
| `llr_19_config` | `02-functional/cli/config.sdoc` |
| `llr_20_shell` | `02-functional/cli/shell.sdoc` |
| `llr_21_command_ir_json_dump` | `02-functional/cli/command-ir-json-dump.sdoc` |
| `llr_22_man_pages` | `man-pages.sdoc` |
| `llr_23_markdown_docs` | `markdown-docs.sdoc` |
| `llr_24_style_color` | `02-functional/style/color.sdoc` |
| `llr_25_style_style` | `02-functional/style/style.sdoc` |
| `llr_26_style_render` | `02-functional/style/render.sdoc` |
| `llr_27_style_hyperlink` | `02-functional/style/hyperlink.sdoc` |
| `llr_28_style_ansi` | `02-functional/style/ansi.sdoc` |
| `llr_29_style_width` | `02-functional/style/width.sdoc` |
| `llr_30_style_adaptive` | `02-functional/style/adaptive.sdoc` |
| `llr_31_reflow_options` | `02-functional/reflow/options.sdoc` |
| `llr_32_reflow_wrap` | `02-functional/reflow/wrap.sdoc` |
| `llr_33_reflow_fill` | `02-functional/reflow/fill.sdoc` |
| `llr_34_reflow_indent_dedent` | `02-functional/reflow/indent_dedent.sdoc` |
| `llr_35_reflow_truncate` | `02-functional/reflow/truncate.sdoc` |
| `llr_36_reflow_ansi` | `02-functional/reflow/ansi.sdoc` |
| `llr_37_reflow_width` | `02-functional/reflow/width.sdoc` |
| `llr_38_reflow_tabs` | `02-functional/reflow/tabs.sdoc` |
| `llr_39_nfr` | `03-non-functional.sdoc` |
| `llr_41_terminal_capacity` | none (synthesized, ADR-0019; no legacy document) |

`01-vision.sdoc` is dispositioned in `legacy_dispositions.yaml` (absorbed into
the CONOPS); `index.sdoc` and `02-functional.sdoc` hold no requirement.

### Statement shape

```yaml
meta:
  legacy_file: docs/requirements/02-functional/cli/exit-codes.sdoc
context: |-
  Declared exit codes: the per-command declaration API, the conventional
  bundles and the help section that documents them.
description:
  1:
    text: |-
      When an application declares an exit code on a command, the framework
      shall record the code and its description on that command only.
    parent_req:
      - hlr_1_cli_commands.4
    verification: test
    implemented_by:
      - Aclida.CLI.Command
      - Aclida.CLI.Commands.Root_Command.Add_Exit_Code
    meta:
      legacy: [REQ-EXIT-002]
      priority: must
      status: implemented
      decision: "split: declaration API and last-write-wins replacement are independent behaviors"
```

## Oracles

Run from the repository root; `uv run --project` keeps the working directory
(`uv --directory` would not, and the relative paths below would break).

```bash
# schema (--complete: every parent, verification and implemented_by present) and EARS
uv run --project engine/requirements --locked reqs validate schema --complete \
    requirements/hlr requirements/llr requirements/backlog/hlr requirements/backlog/llr
uv run --project engine/requirements --locked reqs validate ears \
    requirements/hlr requirements/llr requirements/backlog/hlr requirements/backlog/llr
# requirements-layer trace (CONOPS -> HLR -> LLR); W-TRACE-UNCOVERED on CONOPS
# leaves is expected until every domain has landed, E-* is not
uv run --project engine/requirements --locked reqs trace --layers CONOPS,HLR,LLR \
    --chain requirements/trace_chain.yaml
# lineage: nothing lost, no silent merge or split, vocabulary respected
uv run --project engine/requirements --locked python tools/migration_check.py \
    --files <legacy file substrings>
```

`gmake validate-reqs` runs the first three over the whole corpus with
`--complete`; `gmake trace-check` adds the code and test layers.

## Escalation

A migration or authoring task that hits a decision only a human can make —
no CONOPS leaf fits, two legacy requirements contradict each other, a status
cannot be established — appends a question to `workflow/<feature>/questions.md`
(append-only; format in `workflow/README.md` § `questions.md`) and continues
with the rest; it never invents a leaf, a behavior or a status to close the
gap.
