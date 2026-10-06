# Track 1 pass-1B — requirements staleness inventory

Read-only inventory of the EARS corpus (`requirements/hlr`, `requirements/llr`,
`requirements/backlog/{hlr,llr}`), 2026-10-06, branch `track1-docs-cleanup`.
Nothing in the corpus was edited. Every row cites a `file:line` that was opened.
Statement ids are `<stem>.<key>`. Paths below `requirements/` are written `req/`
in the tables.

## Summary

| Category | Count |
|---|---|
| Backlog statements inventoried | 33 (27 LLR + 6 HLR umbrellas) |
| Contradictions | 16 |
| Duplicates (incl. duplicate clauses and format-parametric pairs) | 20 |
| Refinements | 11 |
| Overlaps (keep both, tighten) | 9 |
| Stale cross-references (rows; ~200 legacy-UID mentions in `text:`) | 26 rows (incl. bulk rows for llr_21/24/30/8) |
| Status spot-check misses | 0 / 10 |
| CONOPS flags | 4 (none needs a CONOPS edit for the proposed dispositions) |
| Open questions | 10 |

Proposed backlog dispositions (33 rows): **promote 4** (hlr_10_docgen_markdown_backlog.1,
llr_23_markdown_docs_backlog.1, llr_39_nfr_backlog.7, .8) · **merge 4** (llr_17_env_backlog.1,
.2, .3 → llr_17_env.30; .5 → llr_9_val.22) · **retire 3** (llr_17_env_backlog.4,
llr_34_reflow_indent_dedent_backlog.1, llr_39_nfr_backlog.11) · **amend 1**
(llr_39_nfr_backlog.4, NFR-COMPAT-002, human decides) · **keep-backlog 21**.

Other findings: each row carries its own disposition (reword / merge-into / keep both). Stale
UIDs are proposed as one bulk replacement sweep in pass-3.

Top 5 findings:

1. **`llr_34_reflow_indent_dedent.1` (traced, implemented) says Indent prefixes "every line"**
   (`req/llr/llr_34_reflow_indent_dedent.yaml:29`). The code prefixes only non-empty lines
   (`libs/reflow/src/aclida-reflow.adb:970-982`), and its own `--@covers` test asserts that
   (`libs/reflow/tests/src/aclida_reflow_indent_dedent_tests.adb:138-148`). The backlog FUNC-REFLOW-026
   statement asks for the opposite policy.
2. **FUNC-MKDN-020 is implemented.** `Emit_Examples` is at
   `libs/docgen/src/aclida_docgen-markdown_renderer.adb:1203-1216`. The test exists but is tagged
   `--@covers none: TAG-GAP` (`libs/docgen/tests/src/aclida_docgen_markdown_renderer_tests.adb:1570`).
   Proposed: promote it, with its umbrella.
3. **Standalone-env backlog (FUNC-ENV-003/006/012) duplicates or contradicts live statements.**
   - .1–.3 restate `llr_17_env.30` (`req/llr/llr_17_env.yaml:626-642`), which the code implements
     (`libs/cli/src/aclida-cli-commands-root_command.adb:4270-4348`).
   - .4 relies on `Group_ID`, which ADR-0033 says "has no enforced semantics"
     (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:285-286`).
   - .5 predates ADR-0034's command-scoped `Add_Constraint`.
4. **Diagnostics text in requirements predates ADR-0030.**
   - `llr_1_cmd.16` acceptance criteria expect `Validation failed:` and `Error: Unknown option 'bogus'.`
     (`req/llr/llr_1_cmd.yaml:294-300`).
   - `llr_15_diagnostics.10` forbids exactly those prefixes (`req/llr/llr_15_diagnostics.yaml:271`).
   - `llr_20_shell.5` and `.9` quote messages that no longer exist.
5. **NFR-COMPAT-002 ("Ada 2012 minimum") is false.** All 7 library `.gpr` files compile with
   `-gnat2022`. At least 300 lines use `[ ]` aggregates and 2 use `String_Literal` aspects.
   An amendment text and a retire alternative are drafted below.

## Backlog table

`S` = status (`appr` approved / `draft`), `P` = priority. Evidence paths are repo-relative.

| Id | Legacy | S | P | Gist (≤12 words) | Evidence | Disposition | Target/Reason |
|---|---|---|---|---|---|---|---|
| hlr_9_docgen_man_backlog.1 | (umbrella FUNC-MAN-022/023/027) | appr | could | Man page layout/format open to caller control (reorder, inject, mdoc) | `libs/docgen/src/aclida_docgen-options.ads:53-60` (all three marked deferred; only `--no-section` exists, `:272`) | keep-backlog | Its three children remain unimplemented |
| hlr_10_docgen_markdown_backlog.1 | (umbrella FUNC-MKDN-020) | draft | should | Render declared examples as Example/Description table | `libs/docgen/src/aclida_docgen-markdown_renderer.adb:1203-1216`, called at `:1410` | promote | Into `hlr_10_docgen_markdown` (new id, or fold into the existing sections umbrella `hlr_10_docgen_markdown.10`). Also fix `source: CONOPS §2.4` (`req/backlog/hlr/hlr_10_docgen_markdown_backlog.yaml:19`) to §5.3: the file header says §5.3, and 7 of the traced markdown HLRs cite §5.3 |
| hlr_13_nfr_backlog.1 | (umbrella NFR-PERF-001..003) | appr | must | Small overhead: fast start, few MB, high parse rate | No benchmark under `libs/*/tests`. CONOPS §7.3 is a ◇ guidance leaf, waived in `requirements/trace_waivers.yaml:5-9` | keep-backlog | The waiver text names this id, so retiring it means a waiver edit and a human sign-off |
| hlr_13_nfr_backlog.2 | (umbrella NFR-COMPAT-003/004) | appr | must | All major OSes, suitable for embedded | CI runs only on `ubuntu-latest` (`.github/workflows/ci.yml:11,23,38,69,92`) | keep-backlog | No macOS/Windows job. See Q6 for COMPAT-004 |
| hlr_13_nfr_backlog.3 | (umbrella NFR-QUAL-001..004) | appr | must | Coverage, semver, security posture, exhaustive API docs | No coverage threshold in `Makefile`. Waiver `requirements/trace_waivers.yaml:11-17` | keep-backlog | Reword `source:` `CONOPS §6.1` (`req/backlog/hlr/hlr_13_nfr_backlog.yaml:45`): §6.1 is the hook lifecycle leaf (`requirements/conops.md:160`), unrelated to quality obligations. §7.4 alone fits (Q9) |
| hlr_13_nfr_backlog.4 | (umbrella NFR-SPARK-001/002) | draft | should | SPARK Gold for parsing/validation core | `SPARK_Mode` on `libs/cli/src/aclida-cli-parsing-lexer.ads:45`, `aclida-cli-parsing-parser.ads:72`, plus AST and Validation specs; Gold not demonstrated | keep-backlog | Partially realized; Gold target not met |
| llr_3_hooks_backlog.1 | FUNC-HOOK-005 | draft | could | SPARK-compatible hook state, provable `Next` chain | `libs/cli/src/aclida-cli-hooks.ads:75` (`SPARK_Mode`), invocation isolated `SPARK_Mode => Off` at `:392` | keep-backlog | Partial: the access-to-subprogram dispatch is still outside SPARK. Text cites `FUNC-CMD-005` as a live id (see Stale cross-references) |
| llr_17_env_backlog.1 | FUNC-ENV-003 | appr | must | Env bind failures via Results chain, no exception/default | `root_command.adb:4334-4341`: conversion errors become `Diag.Append (Diags, Env_Value_Error …)` | merge | Into `llr_17_env.30` (`req/llr/llr_17_env.yaml:641-642`, "propagating any error result") and `.14` (`:309-314`). The behavior exists, but reports through `Diagnostic_List`, not "the `Aclida.Results` result chain". See CONOPS flag C1 on the internal `exception when others` |
| llr_17_env_backlog.2 | FUNC-ENV-006 | appr | must | Reuse constrained conversion pipeline for env values | `root_command.adb:4336` (`Args.Add_Value_From_String (Entity.all, Reading.Value)`) | merge | Into `llr_17_env.30` bullet `:637-638`, which says the same thing |
| llr_17_env_backlog.3 | FUNC-ENV-006 | appr | must | Validator rejection propagates error; no clamp/truncate | Same path, `root_command.adb:4338-4340` (rejection becomes a diagnostic) | merge | Into `llr_17_env.30`, adding "no silent correction" as an explicit bullet with a test. Confirm the test exists in pass-3 (Q2) |
| llr_17_env_backlog.4 | FUNC-ENV-012 | appr | must | Env entities in constraints via `Set_Group_ID` | `Group_ID` is only read by the IR serializer (`libs/cli/src/aclida-cli-command-serialization.adb:1027-1028,1205-1206`). ADR-0033: "it has no enforced semantics today" (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:285-286`) | retire | `legacy_dispositions.yaml`: FUNC-ENV-012 (group part) → `superseded`, by ADR-0034 typed rules (`llr_9_val.22`) |
| llr_17_env_backlog.5 | FUNC-ENV-012 | appr | must | Env constraints as `Typed_Rule` via `Add_Constraint` | `docs/adr/0034-command-scoped-constraints.md:90-93` names "a standalone environment entity in scope" as a valid rule member. `Add_Constraint` overloads at `libs/cli/src/aclida-cli-commands-root_command.ads:876,907` | merge | Into `llr_9_val.22` (`req/llr/llr_9_val.yaml:512-538`): add env entities to the member-visibility rule. The text "registered on the `Root_Command`" (`req/backlog/llr/llr_17_env_backlog.yaml:94-95`) predates ADR-0034 |
| llr_22_man_pages_backlog.1 | FUNC-MAN-022 | appr | could | Caller hook injects ROFF before/after a section | `aclida_docgen-options.ads:55-56` ("deferred") | keep-backlog | — |
| llr_22_man_pages_backlog.2 | FUNC-MAN-023 | appr | could | Caller reorders optional man sections | `aclida_docgen-options.ads:58-60` (only suppression) | keep-backlog | Reword: the section list (`req/backlog/llr/llr_22_man_pages_backlog.yaml:37-38`) omits FILES, STANDARDS, HISTORY, BUGS, COPYRIGHT and custom sections, which `llr_22_man_pages.47` added |
| llr_22_man_pages_backlog.3 | FUNC-MAN-027 | appr | could | Opt-in mdoc(7) output | `libs/docgen/src/aclida_docgen-roff.ads:16` (seam only) | keep-backlog | — |
| llr_23_markdown_docs_backlog.1 | FUNC-MKDN-020 | draft | should | Markdown Examples table, escaped pipes, omitted when absent | `markdown_renderer.adb:1203-1216`. Test `Test_Examples_Table` (`libs/docgen/tests/src/aclida_docgen_markdown_renderer_tests.adb:1569-1592`); omission asserted at `:1879` | promote | New `llr_23_markdown_docs.N`, status implemented. Retag the test `--@covers` (currently `none: TAG-GAP`, `:1570`). See § FUNC-MKDN-020 |
| llr_34_reflow_indent_dedent_backlog.1 | FUNC-REFLOW-026 | appr | must | Indent prefixes every line, including empty/whitespace-only | Code: non-empty only (`libs/reflow/src/aclida-reflow.adb:970-982`, spec `aclida-reflow.ads:235`). Test asserts pass-through (`libs/reflow/tests/src/aclida_reflow_indent_dedent_tests.adb:138-148`) | retire | `legacy_dispositions.yaml`: FUNC-REFLOW-026 → `rejected` ("Python-compatible non-empty policy chosen; see llr_34_reflow_indent_dedent.1"). Conditional on Q1, and pairs with contradiction K1 |
| llr_39_nfr_backlog.1 | NFR-PERF-001 | appr | must | Simple app starts < 100 ms | No benchmark; CONOPS §7.3 guidance (`requirements/conops.md:185-189`) | keep-backlog | The oracle is planned for the pre-release campaign |
| llr_39_nfr_backlog.2 | NFR-PERF-002 | appr | must | Memory footprint < 5 MB | Same | keep-backlog | — |
| llr_39_nfr_backlog.3 | NFR-PERF-003 | appr | should | > 100,000 arguments/second parse rate | Same | keep-backlog | — |
| llr_39_nfr_backlog.4 | NFR-COMPAT-002 | appr | must | Ada 2012 minimum language version | Contradicted: `-gnat2022` in every `.gpr`, Ada 2022 syntax in use (§ NFR-COMPAT-002) | amend | Human decision (pre-decided: pass-3 proposes the amendment). Draft text below. Note `parent_req: hlr_13_nfr.1` (traced HLR) |
| llr_39_nfr_backlog.5 | NFR-COMPAT-003 | appr | must | Works on Linux, macOS, Windows | CI ubuntu-only (`.github/workflows/ci.yml:11`) | keep-backlog | Promotion needs a macOS/Windows CI job |
| llr_39_nfr_backlog.6 | NFR-COMPAT-004 | appr | should | Optimized for resource-limited embedded systems | No embedded target, profile or measurement | keep-backlog | "Optimized" has no oracle. Reword to a measurable target, or retire (Q6) |
| llr_39_nfr_backlog.7 | NFR-DEP-002 | appr | should | Use `pragma Pure` where possible | `pragma Pure` in all three `implemented_by` units: `libs/cli/src/aclida-cli.ads:29`, `aclida-cli-commands.ads:20`, `aclida-cli-parsing.ads:31`. 7 of 93 specs Pure overall | promote | To `llr_39_nfr` with `verification: review` (like `llr_39_nfr.1`) |
| llr_39_nfr_backlog.8 | NFR-DEP-003 | appr | could | readline/ncurses support optional and isolated | No readline/ncurses dependency in any `libs/*/alire.toml` or `libs/*/src` (grep: 0 hits) | promote | `verification: review` ("no such dependency; isolation vacuously holds"), or retire as moot (Q7) |
| llr_39_nfr_backlog.9 | NFR-QUAL-001 | appr | must | Test coverage above 95% | `gmake check-coverage` exists, but no 95% threshold (grep `Makefile`: 0 hits) | keep-backlog | Promotion needs a threshold gate |
| llr_39_nfr_backlog.10 | NFR-QUAL-002 | appr | must | Semantic versioning, backward compatible minor/patch | Pre-release policy (`AGENTS.md` § PROJECT STATUS): breaking changes free, no SemVer signalling | keep-backlog | Becomes live at first public release |
| llr_39_nfr_backlog.11 | NFR-QUAL-003 | appr | must | Zero CVEs in first year | Not a property of the software; no oracle possible | retire | `legacy_dispositions.yaml`: NFR-QUAL-003 → `absorbed` into CONOPS §7.1 (AoRTE) and the security posture of `hlr_13_nfr_backlog.3`. Q8 |
| llr_39_nfr_backlog.12 | NFR-QUAL-004 | appr | should | Exhaustive API docs with examples for public interfaces | Package headers mandatory by convention; no checker | keep-backlog | — |
| llr_39_nfr_backlog.13 | NFR-SPARK-001 | draft | should | Core parsing/validation in SPARK, Gold target | `SPARK_Mode` on lexer/parser/AST/validation specs (see hlr_13_nfr_backlog.4) | keep-backlog | Partial; overlaps CONOPS §7.1 (`requirements/conops.md:168-169`) |
| llr_39_nfr_backlog.14 | NFR-SPARK-002 | draft | could | Prove parser termination, AoRTE, validation correctness | Lexer proofs only (AGENTS.md "77 lexer proofs") | keep-backlog | — |
| llr_39_nfr_backlog.15 | NFR-ARCH-002 | appr | must | Parsed data immutable during execution | Contradicted as worded: `Aclida.CLI.Context` (its own `implemented_by`) is mutated, `libs/cli/src/aclida-cli-context.ads:455,461` | keep-backlog + reword | See contradiction K13 |
| llr_39_nfr_backlog.16 | NFR-ARCH-003 | appr | should | Offer functional-simple and OO interfaces | Not established in this pass | keep-backlog | Q10: does a "functional/simple" interface exist or is it wanted? |

## Duplicates & refinements

| Id A | Id B | Kind | Evidence (quote fragments) | Disposition |
|---|---|---|---|---|
| llr_17_env_backlog.1–.3 (`req/backlog/llr/llr_17_env_backlog.yaml:10-16,30-37,54-56`) | llr_17_env.30 (`req/llr/llr_17_env.yaml:626-642`) | duplicate | A: "invoking the same `Add_Value_From_String`"; B: "invoking `Add_Value_From_String` to convert the value through the constrained-type pipeline … propagating any error result" | merge-into llr_17_env.30 (see backlog table) |
| llr_17_env_backlog.5 (`req/backlog/llr/llr_17_env_backlog.yaml:92-97`) | llr_9_val.22 (`req/llr/llr_9_val.yaml:512-538`) | refinement | A: "Typed_Rule instances registered on the `Root_Command` via `Add_Constraint`"; ADR-0034 `:90-93` includes env entities | merge-into llr_9_val.22 |
| llr_17_env.15 (`req/llr/llr_17_env.yaml:330-333`) | llr_17_env.27 (`:571-574`) | duplicate | A: "without including the raw value in any error message, diagnostic or log entry"; B: "omit its raw value from every error message, diagnostic and log entry" | merge-into llr_17_env.27 |
| llr_17_env.24 (`req/llr/llr_17_env.yaml:513-516`) | llr_17_env.28 (`:590-594`) | duplicate | Both: help shows name/description only, "never the current environment value" | merge-into llr_17_env.28 (keeps the `[sensitive]` marker) |
| llr_17_env.26 (`req/llr/llr_17_env.yaml:552-556`) | llr_17_env.35 (`:736-739`) | duplicate | A: "the inheritable entities of its ancestors root-first followed by its own entities in declaration order"; B: same, "root-first, then the command's own entities" | merge-into llr_17_env.35 (keep 26's `Inheritable => True` remark) |
| llr_17_env.7 (`req/llr/llr_17_env.yaml:159-164`) | llr_17_env.19 (`:412-415`) | duplicate | Both: `One_Or_More` mandatory, `Zero_Or_More` optional | merge-into llr_17_env.7 |
| llr_20_shell.3 (`req/llr/llr_20_shell.yaml:58-66`) | llr_18_env_prefix_binding.4 (`req/llr/llr_18_env_prefix_binding.yaml:77-81`) | duplicate | A: "is not applied when an explicit mapping is already present … opt-in"; B: "explicit `Set_Env_Name` mapping precedence over prefix derivation … empty prefix leaving derivation disabled" | merge-into llr_18_env_prefix_binding.4 (keep A's `APP_FOO_BAR` example) |
| llr_18_env_prefix_binding.3 (`req/llr/llr_18_env_prefix_binding.yaml:50-62`) | llr_20_shell.5/.7/.8/.9 | refinement (restates) | A: "following the FUNC-SHELL-002 semantics exactly", then bullets restating B | reword A to reference llr_20_shell.5/.7/.8/.9 |
| hlr_6_cli_env_config.2 (`req/hlr/hlr_6_cli_env_config.yaml:31-35`) | hlr_7_cli_shell.1 (`req/hlr/hlr_7_cli_shell.yaml:12-15`) | duplicate (HLR) | A: "fall back to its environment variable"; B: "obtain option and argument values from environment variables" | reword to disjoint scopes (hlr_6.2 naming/precedence, hlr_7.1 binding), or reparent llr_20_shell.1–9 to hlr_6.2 (Q5) |
| llr_12_help.1 (`req/llr/llr_12_help.yaml:15-17`) | llr_12_help.9 (`:191-193`) | duplicate | Both: positional arguments omitted from `Options:` | drop the clause from llr_12_help.9 |
| llr_7_exit_codes.5 (`req/llr/llr_7_exit_codes.yaml:96-100`) | llr_19_config.13 (`req/llr/llr_19_config.yaml:234-238`) | duplicate | Both define the canonical exit-code constants | keep llr_19_config.13; reword 7.5 to "reuse" (and fix the package name, K11) |
| llr_7_exit_codes.7 (`req/llr/llr_7_exit_codes.yaml:145-146`) | llr_15_diagnostics.11 (`req/llr/llr_15_diagnostics.yaml:301-305`) | duplicate | Both: usage errors exit 64 (EX_USAGE) | merge-into llr_15_diagnostics.11 |
| llr_14_doc_facts.4 (`req/llr/llr_14_doc_facts.yaml:103-106`) | llr_21_command_ir_json_dump.25 (`req/llr/llr_21_command_ir_json_dump.yaml:1128-1130`) | duplicate | Both list the `x-aclida-builtin-role` values | merge emission into 21.25; 14.4 keeps "no new declaration" |
| llr_21_command_ir_json_dump.15 (`:610-613`) | llr_21_command_ir_json_dump.22 (`:933-936`) | duplicate | Both: "`maximum` is omitted when unbounded … 1024 sentinel is retired" | keep in 21.22 only |
| llr_21_command_ir_json_dump.9 (`:372-373`), .15 (`:601-605`) | llr_21_command_ir_json_dump.22 (`:951`) | duplicate (×3) | Completion-hint spelling stated three times | keep in 21.15 |
| llr_22_man_pages.27 (`req/llr/llr_22_man_pages.yaml:594-598`) | llr_23_markdown_docs.40 (`req/llr/llr_23_markdown_docs.yaml:821-828`) | duplicate | A: "free of any ``Aclida.CLI.*`` import"; B: "shall not import or compile against any ``Aclida.CLI.*`` unit" | merge-into llr_23_markdown_docs.40 (format-neutral) |
| llr_22_man_pages.3 (`req/llr/llr_22_man_pages.yaml:73-77`) | llr_23_markdown_docs.7 (`req/llr/llr_23_markdown_docs.yaml:138-142`) | duplicate | A: "no run-time ``--man`` … flag … no ``libs/cli`` unit exposes a manual-page-generation entry point"; B: same for Markdown | merge into one "no runtime doc-generation flag or entry point" statement |
| llr_22_man_pages.15 (`req/llr/llr_22_man_pages.yaml:336-340`) | llr_23_markdown_docs.35 (`req/llr/llr_23_markdown_docs.yaml:718-721`) | duplicate | Both: byte-identical output across invocations | merge into one format-neutral determinism statement (keep B's four-backend clause) |
| llr_22_man_pages.1 (`req/llr/llr_22_man_pages.yaml:29-34`) | llr_23_markdown_docs.1/.2 (`req/llr/llr_23_markdown_docs.yaml:22-26,42-45`) | overlap | Both derive input only from the `__dump-registry` dump | keep both; extract the shared input rule |
| llr_22_man_pages.31/.30/.29 (`:686-688`, `:666-669`, `:640-646`) | llr_23_markdown_docs.41–.44/.46 (`:848-852,867-870,889-909,949-951`) | duplicate (format-parametric) | Same fixture list ("root-only CLI, a multi-subcommand tree …"), linter-when-available rule, single golden set | merge into format-parametric statements |
| llr_22_man_pages.11 (`req/llr/llr_22_man_pages.yaml:249-250`) | llr_22_man_pages.21 (`:458-465`) | duplicate | Both: separator default `-`, configurable | merge-into llr_22_man_pages.11 |
| llr_23_markdown_docs.37 (`req/llr/llr_23_markdown_docs.yaml:757-764`) | llr_23_markdown_docs_backlog.1 AC-3 (`req/backlog/llr/llr_23_markdown_docs_backlog.yaml:20,28`) | duplicate | A lists Examples in the omit-when-absent set; B AC-3 "no ``## Examples`` heading" | drop AC-3 on promotion |
| llr_12_help.3 (`req/llr/llr_12_help.yaml:52-53`) | llr_12_help.19 (`:429-445`) | refinement | A: "define usage examples"; B details them | merge-into llr_12_help.19 |
| llr_3_hooks.4 (`req/llr/llr_3_hooks.yaml:95-98`) | llr_3_hooks.12 (`:291-294`) | refinement | B adds the equal-priority and global-first order | merge-into llr_3_hooks.12 |
| llr_19_config.1 (`req/llr/llr_19_config.yaml:10-14`) | llr_19_config.2 (`:29-35`) | refinement | B details A | keep A as an umbrella or merge |
| llr_20_shell.26 (`req/llr/llr_20_shell.yaml:703-710`) | llr_20_shell.30 (`:792-794`) | refinement | Both define the "exclude already-used options" rule | merge |
| llr_20_shell.35 (`:940-950`) | llr_20_shell.36 (`:964-971`) | refinement | B (Fish format) is one acceptance case of A | merge B into A as an AC |
| llr_20_shell.33 (`:894-900`) | llr_20_shell.37 (`:984-1001`) | refinement | A uses `~/.local/share/...`, B `${XDG_DATA_HOME:-~/.local/share}` | reword A to refer to B for paths |
| llr_29_style_width.2 (`req/llr/llr_29_style_width.yaml:56-63`) | llr_37_reflow_width.1 (`req/llr/llr_37_reflow_width.yaml:27-30`) | refinement (parallel) | A: "maintaining no own Unicode width tables"; B: "implementing no Unicode width table … of its own" | keep both; cross-reference (two crates, same Umwi delegation) |
| llr_36_reflow_ansi.5 (`req/llr/llr_36_reflow_ansi.yaml:105-109`) | llr_36_reflow_ansi.6 (`:122-127`) | duplicate (clause) | Both: never break inside an escape sequence | drop the repetition from .6 |
| llr_22_man_pages.45 (`req/llr/llr_22_man_pages.yaml:1056`) | llr_23_markdown_docs.62/.65 (`req/llr/llr_23_markdown_docs.yaml:1277-1283,1341-1352`) | refinement | Order lists differ from code (`libs/docgen/src/aclida_docgen-man_renderer.adb:56-77`, `markdown_renderer.adb:1409-1418` interleave STANDARDS/HISTORY/BUGS/custom) | reword 22.45 to one total order including doc-fact sections; 23.62/.65 reference it |
| llr_23_markdown_docs.53 (`:1094-1103`) | llr_22_man_pages.37–.39 | refinement | A: "using the man renderer's scope rules … its English relationship sentences" | reword A to cite llr_22_man_pages.38/.39 by id |
| llr_22_man_pages.22 (`:479-485`) | llr_22_man_pages.47 (`:1105`) | overlap | Both: suppression via `--no-section` | reword .47 to refer to .22 |
| llr_17_env.30 (`:626-628`) | llr_17_env.34 (`:717-720`) | overlap | Both: "each … entity in scope on the resolved command" | reword .30 to cite .34's scope rule |
| llr_17_env.12/.13 | llr_17_env.30 (`:634-636`) | overlap | Presence-mode synthesis restated in .30 | keep .12/.13; .30 keeps only the `Set_Value_Source` step |
| llr_14_doc_facts.1–.3 | llr_21_command_ir_json_dump.25 (`:1113-1127`) | overlap | `info.license/contact/x-aclida-man` IR shapes in both | 14.x = declaration API, 21.25 = emission; trim one side |
| llr_13_help_topics.1 (`req/llr/llr_13_help_topics.yaml:16-20`) | llr_13_help_topics.4/.5/.6/.8/.9 | overlap (umbrella repeats) | .1 restates its children | reduce .1 to a pointer, or retire |
| llr_13_help_topics.4 (`req/llr/llr_13_help_topics.yaml:101-102`) | llr_3_hooks.8/.11 (`req/llr/llr_3_hooks.yaml:178-181,261-262`) | overlap | A: "without invoking any handler, hook or middleware stage"; B: `On_Initialize` runs for every invocation | reword A to say which hooks run on topic dispatch |
| llr_21_command_ir_json_dump.23 (`:1012-1017`) | llr_21.25 / llr_14_doc_facts.4 | overlap | Built-in marker and role for the same commands in three places | merge into one built-in-marking statement |
| llr_1_cmd.15 (`req/llr/llr_1_cmd.yaml:258-263`) | llr_12_help.17 (`req/llr/llr_12_help.yaml:377-380`), llr_1_cmd.12 (`:207-211`) | overlap | Built-in flag conflict spellings stated three times | keep 1.15; 12.17 refers to it |

## Contradictions

**K1 — Indent empty-line policy: the traced statement contradicts the code and its own covering test.**
- `llr_34_reflow_indent_dedent.1` (`requirements/llr/llr_34_reflow_indent_dedent.yaml:29`): "prepends ``Prefix`` to the beginning of every line of ``Text``".
- The same file's `algorithm_aspects` (`:16`): "Indent splits on U+000A and prefixes the non-empty lines".
- Code: `libs/reflow/src/aclida-reflow.adb:970-982` prefixes only when `Is_Non_Empty` (a line is empty if it holds only space, tab or CR). Spec comment `libs/reflow/src/aclida-reflow.ads:235`: "prepends Prefix to every non-empty line".
- Test `--@covers llr_34_reflow_indent_dedent.1` asserts "empty lines must pass through without prefix" (`libs/reflow/tests/src/aclida_reflow_indent_dedent_tests.adb:139,148`).
- The backlog `llr_34_reflow_indent_dedent_backlog.1` (`requirements/backlog/llr/llr_34_reflow_indent_dedent_backlog.yaml:19-22`) demands all-lines.
- Resolution: reword llr_34.1 to the non-empty policy (whitespace-only lines left unprefixed) and retire the backlog statement (Q1).
- Side note: `aclida-reflow.ads:241,249` tag `FUNC-REFLOW-029` on Indent, but 029 is the Dedent rule `llr_34_reflow_indent_dedent.4` (`requirements/llr/llr_34_reflow_indent_dedent.yaml:85-95`). That is a code tag fix for pass-3.

**K2 — Env section position.**
- `llr_17_env.21` (`requirements/llr/llr_17_env.yaml:450-451`): "position `Section_Environment_Variables` immediately before `Section_Epilogue` by default".
- `llr_7_exit_codes.10` (`requirements/llr/llr_7_exit_codes.yaml:208-209`): Exit codes "immediately after the environment-variable section and before the example section".
- Code `Default_Order` (`libs/cli/src/aclida-cli-help-builder.adb:1416-1430`): … Topics, Environment_Variables, Exit_Codes, Examples, See_Also, Epilogue.
- Resolution: reword 17.21 to "before `Section_Exit_Codes`" (or cite the order once).

**K3 — When pre-run hooks run.**
- `llr_3_hooks.8` (`requirements/llr/llr_3_hooks.yaml:184-185`): "the pre-run hook (FUNC-CMD-004), which runs before parsing".
- `llr_3_hooks.1` (`:26-27`): pre-run hooks "run after parsing and validation are complete".
- Resolution: reword 3.8.

**K4 — Meaning of `Short_Circuit`.**
- `llr_3_hooks.1` (`requirements/llr/llr_3_hooks.yaml:20-22`): "subsequent hooks, validation and the command handler do not execute".
- `llr_3_hooks.5` (`:120-121`): "`Short_Circuit` — skip the remaining hooks and proceed to the next lifecycle phase".
- Resolution: reword 3.1 so stopping the run is `Error`/abort; 3.5/3.13 remain the definition.

**K5 — `On_Finalize` guarantee.**
- `llr_3_hooks.9` (`requirements/llr/llr_3_hooks.yaml:204-205`): runs "unless ``On_Initialize`` short-circuits the entire execution".
- `llr_3_hooks.13` (`:319-321`): at `On_Initialize`, "``Short_Circuit`` … is treated as ``Continue``".
- Resolution: reword 3.9 to "unless an `On_Initialize` hook returns `Error`".

**K6 — Unset Boolean entity vs presence mode.**
- `llr_17_env.6` (`requirements/llr/llr_17_env.yaml:138-142`): an unset Boolean reports `Unset`/`Default` "with no value".
- `llr_17_env.13` (`:281-283`): presence mode synthesises "`false` for an unset variable when `Presence_Means` is True".
- Resolution: scope 17.6 to value-parsing mode.

**K7 — `Group_ID` as a constraint mechanism.**
- `llr_17_env.9` (`requirements/llr/llr_17_env.yaml:203`): "through the validation framework via `Group_ID`".
- `llr_17_env_backlog.4` (`requirements/backlog/llr/llr_17_env_backlog.yaml:74-75`): "existing `Set_Group_ID` mechanism, enabling mutual-exclusion …".
- ADR-0033 (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:285-286`): "`Group_ID` … has no enforced semantics today". The code only serializes it (`libs/cli/src/aclida-cli-command-serialization.adb:1027-1028`).
- Resolution: reword 17.9 to Typed_Rules/`Add_Constraint`; retire backlog.4.

**K8 — Constraint scope in the IR (ADR-0034).**
- `llr_21_command_ir_json_dump.5` (`requirements/llr/llr_21_command_ir_json_dump.yaml:226`): "``x-aclida-constraints[]`` — root only".
- `llr_21_command_ir_json_dump.24` (`:1037-1040`): emitted "on the command object of their declaring command".
- ADR-0034 (`docs/adr/0034-command-scoped-constraints.md:88-95`) makes constraints command-scoped.
- Also stale: `llr_17_env_backlog.5` "registered on the `Root_Command`" (`requirements/backlog/llr/llr_17_env_backlog.yaml:94-95`).
- Resolution: reword the 21.5 bullet to point at 21.24.

**K9 — Diagnostic rendering predates ADR-0030.**
- `llr_1_cmd.16` acceptance criteria (`requirements/llr/llr_1_cmd.yaml:294-300`): stderr "holds ``Validation failed:`` then ``--output: required option is missing``" and "``Error: Unknown option 'bogus'.``".
- `llr_15_diagnostics.10` (`requirements/llr/llr_15_diagnostics.yaml:271`): "it holds no `Error:` or `Validation failed:` prefix".
- Same staleness:
  - `llr_20_shell.5` (`requirements/llr/llr_20_shell.yaml:113`), sample "`Invalid value for option '--port': environment variable PORT=\"abc\" is not a valid integer`".
  - `llr_20_shell.9` (`:223`), label "`Env <NAME>: …`".
- Resolution: reword the ACs to ADR-0030 rendering, or assert only exit code and channel. Reword the shell samples to "a diagnostic whose note names the variable" (as `llr_17_env.16` already does).

**K10 — Where man/Markdown are produced from.**
- `hlr_4_cli_help.7` (`requirements/hlr/hlr_4_cli_help.yaml:97-99`): "expose the generated help as terminal text from which the manual-page and Markdown surfaces are produced".
- `llr_12_help.2` (`requirements/llr/llr_12_help.yaml:33-36`): man and Markdown "are produced outside the application process by schema-only tools that consume the machine-readable command description".
- Resolution: reword the HLR to "from the same declaration".

**K11 — Package name.**
- `llr_7_exit_codes.5` (`requirements/llr/llr_7_exit_codes.yaml:97`): "``Aclida.CLI.Defaults``".
- Code: the only Defaults package is `Aclida.Defaults` (`libs/cli/src/aclida-defaults.ads`), as `llr_19_config.13` says.
- Resolution: reword.

**K12 — ANSI families and the style dependency in reflow.**
- `llr_36_reflow_ansi.1` (`requirements/llr/llr_36_reflow_ansi.yaml:25-30`) recognises only `ESC [ … <final-letter>` and two-byte `ESC <byte>`.
- `llr_28_style_ansi.3`/`.4` (`requirements/llr/llr_28_style_ansi.yaml:69-70` ff.) require full OSC/DCS/SOS/PM/APC handling in the style library. An OSC 8 hyperlink from style is therefore mis-measured by reflow.
- The same statement says reflow depends on style "only at test time, never at the Ada ``with``-clause level". `libs/reflow/alire.toml:20` lists `aclida_style = "*"` under the main `[[depends-on]]`. The `with` half holds; the manifest half does not.
- Resolution: decide string-sequence scope for reflow (Q3); reword the dependency clause or move the dependency.

**K13 — NFR-ARCH-002 immutability vs the mutable execution context.**
- `llr_39_nfr_backlog.15` (`requirements/backlog/llr/llr_39_nfr_backlog.yaml:255-257`): "keep parsed data structures immutable during the execution phase", `implemented_by: Aclida.CLI.Context` (`:263`).
- `llr_3_hooks.7` (`requirements/llr/llr_3_hooks.yaml:160-162`) mandates "the existing execution-context mutation pattern (``Set_Metadata``, ``Set_Error``)". Code: `libs/cli/src/aclida-cli-context.ads:455,461` (`in out Execution_Context`).
- Resolution: reword ARCH-002 to "the parsed AST/command model"; drop `Aclida.CLI.Context` from `implemented_by`.

**K14 — Markdown CLI flag name.**
- `llr_23_markdown_docs.1` (`requirements/llr/llr_23_markdown_docs.yaml:25`): "`<tool> --output-format markdown`".
- Code: `Long_Name => "format"` (`libs/docgen/src/aclida_docgen-command.adb:98`). `llr_23_markdown_docs.48` uses `--format`.
- Resolution: reword to `--format markdown`.

**K15 — NFR-COMPAT-002 vs the build.**
- `llr_39_nfr_backlog.4` (`requirements/backlog/llr/llr_39_nfr_backlog.yaml:70`): "Ada 2012 as its minimum language version".
- The code is Ada 2022 (`libs/cli/aclida_cli.gpr:49,52`, …). See § NFR-COMPAT-002.

**K16 — Dependency rule vs manifests.**
- `llr_39_nfr.2` (`requirements/llr/llr_39_nfr.yaml:40-42`, implemented): "admitting a third-party crate only when a recorded architecture decision requires it".
- `libs/reflow/alire.toml:10-20` depends on `sparklib`, `functional`, `distance`, `vaton`, `radix_literals`, `termicap`, `aclida_style`. Its `libs/reflow/src` units `with` only Umwi and String_Types (scan finding), and grep of `docs/adr/*.md` finds no ADR naming `sparklib`.
- Resolution: a code/manifest cleanup (prune unused crates per crate) plus the missing ADR coverage; or reword llr_39_nfr.2. Not a requirement-only fix (Q4).

## Stale cross-references

Legacy UIDs cited as live ids inside `text:` blocks: about 201 mentions across 25 files, counted by a state-machine scan over `text:` only (meta, `legacy`, `legacy_parent`, `decision` and comments excluded). Biggest files: `llr_21_command_ir_json_dump.yaml` 88, `llr_30_style_adaptive.yaml` 32, `llr_24_style_color.yaml` 11, `llr_8_parse.yaml` 10, `llr_9_val.yaml` 10. hlr/ files have none in `text:`. Proposed: one bulk pass-3 sweep that replaces each UID with the statement id that carries it in `meta.legacy`. Representative and non-UID rows:

| Id | file:line | Stale reference | Replacement |
|---|---|---|---|
| llr_23_markdown_docs.64 | req/llr/llr_23_markdown_docs.yaml:1322 | "REQ-MKDN-008..011 and FUNC-MKDN-020" | `llr_23_markdown_docs.53`–`.62` and the promoted Examples statement |
| llr_23_markdown_docs.57 | req/llr/llr_23_markdown_docs.yaml:1177 | "only where REQ-MKDN-010 says" | `llr_23_markdown_docs.58`/`.59` |
| llr_23_markdown_docs.41 | req/llr/llr_23_markdown_docs.yaml:850 | path `libs/man/test-data/dumps/showcase_app.json` (`libs/man` does not exist) | `libs/docgen/test-data/dumps/…` |
| llr_23_markdown_docs.1 | req/llr/llr_23_markdown_docs.yaml:25 | `--output-format` (K14) | `--format` |
| llr_23_markdown_docs_backlog.1 | req/backlog/llr/llr_23_markdown_docs_backlog.yaml:18,20 | FUNC-MKDN-016, FUNC-MKDN-019 | `llr_23_markdown_docs.31`/`.32`, `llr_23_markdown_docs.37` |
| llr_21_command_ir_json_dump.14 | req/llr/llr_21_command_ir_json_dump.yaml:558 | "FUNC-MAN-020 of ``docs/requirements/man-pages.sdoc``" (the only live `.sdoc` path in any `text:`) | `llr_22_man_pages.20` |
| llr_21_command_ir_json_dump.1 | req/llr/llr_21_command_ir_json_dump.yaml:44,47 | REQ-IRJSON-002..022, -009 | `llr_21_command_ir_json_dump.4`–`.25`, `.12` |
| llr_21_command_ir_json_dump.5 | req/llr/llr_21_command_ir_json_dump.yaml:207 | "``x-aclida-examples[]`` — REQ-IRJSON-016" | `llr_21_command_ir_json_dump.19` |
| llr_21_command_ir_json_dump.* | req/llr/llr_21_command_ir_json_dump.yaml:136–1110 (88 hits) | REQ-IRJSON-0NN; mapping 002→4, 003→5, 004→6, 005→7, 006→8, 007→10/9, 008→11, 009→12, 010→13, 011→14, 012→15, 013→16, 015→18, 016→19, 017→20, 018→21, 019→22, 020→23, 021→24, 022→25; plus FUNC-PARSE/ENV/HELP/MAN/MKDN/DOCF/VAL UIDs | per mapping. Also the shorthand at `:199`, `:250`, `:635`, `:1110` (`-014, -015 …`, `/-002`, `002/013/014`, `001..004`) |
| llr_29_style_width.1 | req/llr/llr_29_style_width.yaml:28 | FUNC-STYLE-040 through FUNC-STYLE-046 | `llr_28_style_ansi.1`–`.7` |
| llr_28_style_ansi.5 | req/llr/llr_28_style_ansi.yaml:111,114 | FUNC-STYLE-043, FUNC-STYLE-041 | `llr_28_style_ansi.4`, `.2` |
| llr_37_reflow_width.4 | req/llr/llr_37_reflow_width.yaml:90 | FUNC-REFLOW-009 | `llr_31_reflow_options.5` |
| llr_12_help.16 | req/llr/llr_12_help.yaml:328 | FUNC-CONF-010 | the llr_19_config statement carrying FUNC-CONF-010 (`.4`/`.5`, confirm in pass-3) |
| llr_17_env.23 | req/llr/llr_17_env.yaml:496 | FUNC-HELP-001 | `llr_12_help.1` |
| llr_17_env.33 | req/llr/llr_17_env.yaml:702 | FUNC-PARSE-027 | `llr_8_parse.39`–`.41` |
| llr_1_cmd.6 | req/llr/llr_1_cmd.yaml:102 | FUNC-PARSE-027 | `llr_8_parse.39`–`.41` |
| llr_18_env_prefix_binding.3 | req/llr/llr_18_env_prefix_binding.yaml:50 | "FUNC-SHELL-002 semantics" | `llr_20_shell.5/.7/.8/.9` |
| llr_3_hooks.1/.2/.3/.8 | req/llr/llr_3_hooks.yaml:26,55,79,184 | FUNC-CMD-004 | `llr_1_cmd.4` |
| llr_3_hooks.11 | req/llr/llr_3_hooks.yaml:245,264 | FUNC-HOOK-003, FUNC-HOOK-001 | `llr_3_hooks.3`, `.1` |
| llr_3_hooks_backlog.1 | req/backlog/llr/llr_3_hooks_backlog.yaml:21 | FUNC-CMD-005 | `llr_1_cmd.5` |
| llr_7_exit_codes.1 | req/llr/llr_7_exit_codes.yaml:20 | REQ-EXIT-002 through REQ-EXIT-008 | `llr_7_exit_codes.2`–`.14` |
| llr_9_val.22 | req/llr/llr_9_val.yaml:519,538 | FUNC-PARSE-027, FUNC-ENV-014, REQ-IRJSON-021 | `llr_8_parse.39`–`.41`, `llr_17_env.32`–`.37`, `llr_21_command_ir_json_dump.24` |
| llr_6_execution_context_narrow.7/.8/.9 | req/llr/llr_6_execution_context_narrow.yaml:120,144,168 | FUNC-ECN-001..005 | `llr_6_execution_context_narrow.1`–`.5` |
| llr_30_style_adaptive.* | req/llr/llr_30_style_adaptive.yaml:31–392 (32 hits) | FUNC-STYLE-0NN | per `meta.legacy` (e.g. `:31` FUNC-STYLE-064 → `llr_30_style_adaptive.5`) |
| llr_24_style_color.* | req/llr/llr_24_style_color.yaml:191–334 (11 hits) | FUNC-STYLE-005/012/013/016/028/077/078 | per `meta.legacy` |
| llr_8_parse.* | req/llr/llr_8_parse.yaml:67,235,250,252,253,305,342,551,778,963 | FUNC-PARSE-0NN, FUNC-SHELL-002-F | per `meta.legacy` |

Not statement text, noted for completeness:
- `llr_9_val` `context` (`requirements/llr/llr_9_val.yaml:22`) still says rules are "evaluated on the root command", which is stale after ADR-0034.
- `requirements/README.md` Escalation points to `.ai/track0/questions.md`; the Track 1 channel is `workflow/<feature>/questions.md`.

## FUNC-MKDN-020

Statement `llr_23_markdown_docs_backlog.1`
(`requirements/backlog/llr/llr_23_markdown_docs_backlog.yaml:12-44`): "When a command carries
``x-aclida-examples`` in the dump, the documentation tool shall emit an Examples subsection as a
table with the columns ``Example`` and ``Description`` …". It has `status: draft` and a
`status_note: undetermined`.

Facts:
- **Renderer emits it today.**
  - `Emit_Examples` is at `libs/docgen/src/aclida_docgen-markdown_renderer.adb:1203-1216`.
    - It returns early when there are no examples (`:1205`).
    - It writes `Append_Table_Header (B, "Example", "Description")` (`:1209`).
    - The command goes in a code span, passed through `Table_Safe` to escape `|` (`:1213`).
    - The description is escaped with `Escape_Table_Cell`.
  - It is called in the page sequence at `:1410`.
  - The section order slot is `H_Examples` (`:51`).
- **Tests exist but are untagged.**
  - `Test_Examples_Table` (`libs/docgen/tests/src/aclida_docgen_markdown_renderer_tests.adb:1569-1592`) asserts the heading, the exact row `` | `myapp list \| wc -l` | Count | `` (escaped pipe, AC-1/AC-2 shape), and Examples-before-Exit-status. Its tag reads `--@covers none: TAG-GAP, no requirement cited by the legacy test` (`:1570`).
  - The omission case (AC-3) is asserted at `:1879`.
  - The code tag is `@relation(FUNC-HELP-019)` (`:1202`), not FUNC-MKDN-020.
- **IR field.**
  - The renderer reads the `x-aclida-examples` facet, not the ADR-0035 documentation facts. `llr_14_doc_facts` has no examples statement.
  - The facet is fixed by ADR-0033 (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:105`: "`x-aclida-examples[] {command, description?}`; base `examples` not emitted").
  - The producer requirement is `llr_21_command_ir_json_dump.19` (`requirements/llr/llr_21_command_ir_json_dump.yaml:758-779`, REQ-IRJSON-016). It is emitted at `libs/cli/src/aclida-cli-command-serialization.adb:1778-1786` and fed by `Add_Dump_Example`.
  - The reader accepts both `x-aclida-examples` and `examples` (`libs/docgen/src/aclida_docgen-json_reader.adb:2406`).
- **Man counterpart is traced.** `llr_22_man_pages.17` (FUNC-MAN-017, `requirements/llr/llr_22_man_pages.yaml:373-390`) is traced and implemented (`aclida_docgen-man_renderer.adb:1367-1379`).

Options:
1. **Promote (recommended).**
   - Move the statement to `llr_23_markdown_docs` as a new id with `status: implemented`, `meta.legacy: [FUNC-MKDN-020]`.
   - Drop AC-3, which duplicates `llr_23_markdown_docs.37`.
   - Retag `Test_Examples_Table` with `--@covers <new id>`, and add a FUNC-MKDN-020 tag next to `@relation(FUNC-HELP-019)` or replace it.
   - Move `hlr_10_docgen_markdown_backlog.1` into `hlr_10_docgen_markdown`, or reparent to `hlr_10_docgen_markdown.10`, and delete the backlog umbrella.
   - Update `llr_23_markdown_docs.64:1322` to the new id.
2. **Promote by merging into `llr_23_markdown_docs.37` or the section-order statement `.62`.** Fewer ids, but it loses the AC-1/AC-2 row format, which is the testable content.
3. **Keep draft until the tag lands.** This is the status quo, and the audit rule already permits evidence by reading the package. It leaves a traced behavior outside the chain and a dangling reference in `llr_23_markdown_docs.64`.

## NFR-COMPAT-002

Statement `llr_39_nfr_backlog.4` (`requirements/backlog/llr/llr_39_nfr_backlog.yaml:68-85`):

> The framework shall support Ada 2012 as its minimum language version.

It has `priority: must` and `status: approved`, with `status_note: "undetermined: … builds with the -gnat2022 switch …"`. Its `parent_req` is `hlr_13_nfr.1` (traced, implemented), which reads "requiring nothing beyond the declared Ada language baseline" (`requirements/hlr/hlr_13_nfr.yaml:24-26`). The amended text fits that parent unchanged.

**Language mode.** Every library builds in Ada 2022 mode:
- `libs/cli/aclida_cli.gpr:49,52` (`"-gnat2022"`)
- `libs/common/aclida_common.gpr:15`
- `libs/docgen/aclida_docgen.gpr:32`
- `libs/style/aclida_style.gpr:49,52`
- `libs/reflow/aclida_reflow.gpr:49,52`
- `libs/layout/aclida_layout.gpr:49,52`
- `libs/aclida_terminal/aclida_terminal.gpr:49,52`

`AGENTS.md` states the policy as "Ada 2022 mode".

**Ada 2022 constructs in library sources** (`libs/*/src`, comment lines excluded):

| Construct | Count | Examples |
|---|---|---|
| `[ ]` array aggregates (incl. `[others => …]`, `[]`, named `[1 => …]`) | ≥ 300 lines in 55 files (cli 254, docgen 31, reflow 7, style 7, terminal 1); `[others` alone 70 lines / 31 files | `libs/cli/src/aclida-cli-suggestions.adb:36` (`[others => No_Suggestion]`); `libs/cli/src/aclida-cli-validation-typed_rules.adb:64` (`[Eff_Desc, Cond_Desc]`); `libs/cli/src/aclida-cli-commands-root_command.adb:1896` (`Params => []`); `libs/cli/src/aclida-cli-help-builder.adb:773` (`[1 => ASCII.LF]`); `libs/cli/src/aclida-cli-help-builder.adb:1417-1430` (`Default_Order := [Section_Header, …]`) |
| User-defined literal aspect `String_Literal` | 2 | `libs/cli/src/aclida-cli-arguments.ads:269` (`type Hint_Text is private with String_Literal => To_Hint_Text;`), `:296` (`Delimiter_Set … String_Literal => To_Delimiter_Set`) |
| `@` target name, declare expressions, `'Reduce`, delta aggregates, `with Static`, `Integer_Literal`/`Real_Literal`, iterator filters, `Put_Image`, `Aggregate` aspect | 0 each | — (18 hits of "(declare" are inside string literals, e.g. `libs/cli/src/aclida-cli-types-constrained-enumerations.ads:315`) |

So the Ada 2012 claim fails on two independent constructs. Bracket aggregates are pervasive, and `String_Literal` is part of the public API (`Hint_Text`, `Delimiter_Set`), so callers' code depends on it too.

**Compiler floor evidence.**
- No crate pins `gnat`/`gnat_native`.
- The only GNAT-family pin is `gnatprove = "^15.1.0"` (`libs/cli/alire.toml:42`; same in common, style, reflow, layout, aclida_terminal). With `sparklib ^15.1.0`, this binds the Alire solution to the GNAT/SPARK 15 toolchain line.
- CI uses `alire-project/setup-alire@v4` with no version pin (`.github/workflows/ci.yml:47`).

**Draft A — amend (recommended):**

```yaml
  4:
    text: |-
      The framework shall build its library crates in Ada 2022 mode, as its
      minimum language version, with a GNAT toolchain no older than the one
      matching the crates' pinned SPARK prover (GNAT 15, as implied by
      ``gnatprove ^15.1.0``), and with no compiler-specific package.
    parent_req:
      - hlr_13_nfr.1
    verification:
      - method: review
        justification: "every libs/*/*.gpr passes -gnat2022; alire.toml pins gnatprove ^15.1.0"
    implemented_by:
      - Aclida.CLI
      - Aclida
    meta:
      legacy: [NFR-COMPAT-002]
      priority: must
      status: implemented
      decision: "amended: the legacy Ada 2012 floor was never enforced; the code uses Ada 2022 aggregates and String_Literal (pass1-reqs.md)"
```

This moves the statement to `requirements/llr/llr_39_nfr.yaml`, since it is implemented.

Alternatives:
- If the human prefers not to name a compiler version, drop the GNAT clause. The `no compiler-specific package` clause already lives in `llr_39_nfr.1`, so it can be removed here too.
- A stricter variant adds an oracle. "The CI shall build every library crate with `-gnat2022`" is already true, but it is not a separate check.

**Draft B — retire:**
- Entry in `requirements/legacy_dispositions.yaml`: `NFR-COMPAT-002: { disposition: superseded, by: "hlr_13_nfr.1 (declared Ada language baseline) and AGENTS.md Ada 2022 policy", reason: "Ada 2012 floor contradicted by the Ada 2022 sources (bracket aggregates, String_Literal); the baseline is a build setting, not a behavior" }`.
- Delete the backlog statement.
- Cost: the language baseline then has no LLR, only the HLR's phrase "the declared Ada language baseline", which declares nothing. So prefer A.

## Status spot-check

10 `implemented` LLR statements, one per container, picked with a seeded random choice (seed 20261006). Checks:
- every `implemented_by` name resolves to a package or subprogram declared in `libs/*/src`;
- at least one `--@covers <id>` exists in `libs/*/tests/src`.

| Id | Legacy | implemented_by resolved | `--@covers` (count, first) |
|---|---|---|---|
| llr_29_style_width.1 | FUNC-STYLE-050 | Aclida.Style, Aclida.Style.Visible_Width ✓ | 6 — `libs/style/tests/src/aclida_style_width_tests.adb:132` |
| llr_11_constrained_enumerations.7 | FUNC-CE-002 | …Constrained.Enumerations, Aclida.CLI.Arguments, Aclida.CLI.Help ✓ | 13 — `libs/cli/tests/src/aclida_enum_description_help_tests.adb:83` |
| llr_14_doc_facts.4 | FUNC-DOCF-004 | Aclida.CLI.Commands.Root_Command, Aclida.Defaults ✓ | 2 — `libs/cli/tests/src/aclida_doc_facts_tests.adb:100` |
| llr_28_style_ansi.2 | FUNC-STYLE-041 | Aclida.Style, Aclida.Style.Strip_Ansi ✓ | 5 — `libs/style/tests/src/aclida_style_ansi_tests.adb:195` |
| llr_2_cmd_prerequisites.2 | FUNC-CMD-017 | Aclida.CLI.Prerequisites ✓ | 4 — `libs/cli/tests/src/aclida_cli_prerequisites_tests.adb:230` |
| llr_19_config.6 | FUNC-CONF-011 | Aclida.Defaults ✓ | 1 — `libs/cli/tests/src/aclida_unified_defaults_tests.adb:40` |
| llr_25_style_style.2 | FUNC-STYLE-011 | Aclida.Style, Aclida.Style.New_Style ✓ | 4 — `libs/style/tests/src/aclida_style_builder_tests.adb:279` |
| llr_32_reflow_wrap.1 | FUNC-REFLOW-010 | Aclida.Reflow.Wrap ✓ | 2 — `libs/reflow/tests/src/aclida_reflow_wrap_tests.adb:288` |
| llr_30_style_adaptive.17 | FUNC-STYLE-091 | Aclida.Style, Aclida.Style.With_Unknown_Background_Fallback ✓ | 4 — `libs/style/tests/src/aclida_style_v2_render_tests.adb:558` |
| llr_36_reflow_ansi.4 | FUNC-REFLOW-043 | Aclida.Reflow.Wrap ✓ | 2 — `libs/reflow/tests/src/aclida_reflow_ansi_tests.adb:268` |

Result: 10/10 pass, no miss.

Out-of-sample observation: `llr_34_reflow_indent_dedent.1` passes both checks, yet the covering test contradicts the statement (K1). This sampling method cannot catch that kind of error.

## CONOPS flags

No proposed disposition needs a CONOPS change. These points touch the signed CONOPS; any edit would need a re-signoff.

- **C1 — CONOPS §7.1** (`requirements/conops.md:168-174`): "never an exception used for control flow".
  - The standalone-env binding converts values inside `begin … exception when E : others => Diag.Append (…)` blocks (`libs/cli/src/aclida-cli-commands-root_command.adb:4299-4306,4322-4330,4335-4341`).
  - This is a code-vs-CONOPS tension: the exception is the error channel of `Add_Value_From_String`. It is not a requirement edit; flag it for the code track.
  - `llr_17_env_backlog.1`'s "without raising an exception" wording would be satisfied only after that refactor.
- **C2 — CONOPS §7.2** (`requirements/conops.md:175-180`): "builds and behaves identically on Linux, macOS and Windows". CI runs only on `ubuntu-latest` (`.github/workflows/ci.yml:11`). The leaf stays as is; NFR-COMPAT-003 remains backlog until CI covers it.
- **C3 — CONOPS §7.3 waiver.** `requirements/trace_waivers.yaml:5-9` names `hlr_13_nfr_backlog.1`. Retiring or renumbering the PERF statements would need a waiver edit and human sign-off. None is proposed.
- **C4 — NFR-COMPAT-002 amendment.** No CONOPS leaf mentions Ada 2012 or 2022, so the amendment needs no CONOPS change. §7.2's "depends only on standard Ada" stays true.

## Open questions for the human

1. **Q1 — Indent policy (K1).** Keep the shipped Python-compatible non-empty-line policy: reword `llr_34_reflow_indent_dedent.1` and retire FUNC-REFLOW-026. **yes / no** (no = change the code to all-lines)
2. **Q2 — Env backlog .1–.3.** Merge into `llr_17_env.30`, and accept "reported as a diagnostic in the binding phase" as meeting the "Results chain" wording. **yes / no**
3. **Q3 — Reflow and OSC/DCS strings (K12).** Pick one: (a) reflow states that string sequences are out of scope; (b) add a backlog statement for reflow OSC/DCS handling; (c) treat as a defect for the code track.
4. **Q4 — K16 dependency rule.** Pick one: (a) prune unused crates from manifests, code track; (b) reword `llr_39_nfr.2`; (c) both.
5. **Q5 — Env HLR overlap.** Reparent `llr_20_shell.1`–`.9` under `hlr_6_cli_env_config.2` and narrow `hlr_7_cli_shell.1` to completion and value providers. **yes / no**
6. **Q6 — NFR-COMPAT-004 "optimized for embedded".** Pick one: keep-backlog as is / reword to a measurable target / retire.
7. **Q7 — NFR-DEP-003 readline/ncurses.** Pick one: promote with review evidence / retire as moot.
8. **Q8 — NFR-QUAL-003 "zero CVEs in first year".** Retire as a non-software target. **yes / no**
9. **Q9 — `hlr_13_nfr_backlog.3` source.** Drop `CONOPS §6.1` and keep `§7.4` only. **yes / no**
10. **Q10 — NFR-ARCH-003 "functional/simple interface".** Is a distinct simple interface still wanted? Pick one: keep-backlog / retire.
