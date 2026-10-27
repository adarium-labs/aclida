# Track 1 pass-4 — A3 requirement edits, consistency sweep, STATUS/AGENTS refresh: report

Branch `track1-docs-cleanup`, base eeab6a0. Nothing committed.

How the work was split:
- Section A, arc42, `docs/features.md`, `docs/AGENTS.md`, `STATUS.md` and `AGENTS.md` were edited in the main session.
- Two sonnet sub-agents edited the guide (B3) and the tech-spec Status lines (B4). Their edits were reviewed: 11 of their Status edits were reverted (Deviation 3).

## Gates (re-run after the last edit)

| # | Command | Result |
|---|---------|--------|
| 1 | `gmake validate-reqs` | schema and EARS: 58 files, 0 errors. Migration: lost 0, violations 0; 688 statements (hlr 117, llr 571); approved 17, draft 4, implemented 667. Trace: 52 files, 0 errors. The regenerated `docs/requirements-migration-map.md` changed (+5/−4) and is part of this change set. |
| 2 | `gmake trace-check` | 52 files, 0 errors |
| 3 | `python3 /tmp/t1_check_adr.py .` | `35 ADRs …` / `OK: no problems` |
| 4 | `python3 /tmp/p4/check_links.py` | `files: 109  relative links: 138  broken: 0` |
| 5 | `uv run --project engine/requirements --locked python /tmp/p4/check_ids.py --code` | `statements: 688  citations checked: 735  unresolved: 0` |
| 6 | `git diff -U0 -- libs` | empty: no `libs` file changed |
| 8 | `git status --short` | docs, requirements, `STATUS.md`, `AGENTS.md`, migration map, this report |

The checkers:
- **`/tmp/p4/check_links.py`** checks inline and reference links in `docs/**/*.md`, `STATUS.md` and `AGENTS.md`. It skips fenced blocks, code spans of any backtick count, URLs with a scheme, and pure anchors.
- **`/tmp/p4/check_ids.py`** builds the id set from every `description` key under `requirements/`. It scans `docs/**/*.md`, `STATUS.md`, `AGENTS.md`, `README.md` and `requirements/README.md`, plus (`--code`) the `--` comments of `libs/*/src`. It needs PyYAML, hence `uv run` in the engine environment.

## A. Requirements (A3 + pass-3 handoffs)

| Location | Inconsistency | Fix |
|---|---|---|
| `llr_3_hooks.1` | Said a parse-time hook "may modify the argument vector (env expansion, config injection, alias resolution)", contradicting `.10` and the code: `On_Pre_Parse` runs on the discarded `Init_Context`, `root_command.adb:5232-5263` (A3 c). | Observe-and-reject: the only outcomes are Continue / Short_Circuit / Error, and the hook cannot rewrite argv (refs `.4`, `.10`). Added the sentence: any future argv rewriting (e.g. git-style alias expansion) is a first-class feature with its own ADR, never a hook side effect. |
| `llr_3_hooks.1` | Prescribed "the usage-error exit code" for a rejection (A3 b). | "ends the run with a non-zero exit status before parsing", plus a pointer to `llr_3_hooks_backlog.2`. |
| `llr_3_hooks.4` | `Short_Circuit` at Pre_Parse / Post_Parse / Validation_Success: "the run ends with the usage-error exit code". | "a non-zero exit status, llr_3_hooks_backlog.2". |
| `llr_3_hooks.10` | `On_Pre_Parse`: "an abort ends the run with the usage-error code". The closing note called argv rewriting merely "not part of this amendment". | Abort → non-zero exit status (`backlog.2`). The note now states the mechanism: preliminary context discarded, argv built before and read after, so a hook cannot rewrite it. |
| `llr_3_hooks_backlog.yaml` | — | New statement `.2`: when a hook rejection ends the run, a declared hook-rejection status distinct from usage, from the `sysexits(3)` vocabulary (EX_CONFIG/EX_SOFTWARE class), shown in help exit-status and the man page. `status: approved`, `origin: synthesized`. Its decision cites CONOPS §4.2 and A3 b. `status_note` reads "code remediation queued for Track 2 (questions.md A3 b)". Context line updated. |
| `backlog.2` scope (code check) | The packet asked to check every point where a rejection ends the run. | At `On_Initialize` (`Error` only; `Short_Circuit` = Continue per `.12`), `On_Pre_Parse`, `On_Post_Parse` and `On_Validation_Success`, `Usage_Code` is returned (`root_command.adb:5246,5262,5712,6179`). At `On_Pre_Handler` and `On_Post_Handler`, `Error` gives `Exec_*_Hook_Error` with exit 1 and a `handler-error` diagnostic (`aclida-cli-execution.adb:448,492`; `root_command.adb:6316`). All six points are listed in `backlog.2`; the decision records today's codes. |
| `llr_7_exit_codes`, `llr_15_diagnostics` | Checked for wording that ties hook aborts to the usage code. | None found; no change. |
| HLR / other LLRs | grep for argv modification by hooks. | None besides `llr_3_hooks.1`/`.10`. `hlr_1_cli_commands.4` ("observes and intervenes") is consistent. |
| `llr_39_nfr.5` (NFR-COMPAT-002) | Duplicated `.1`'s "no compiler-specific package" clause (A3 e). | Clause dropped. Added the sentence "Compiler independence (no compiler-specific package) is llr_39_nfr.1." The decision is extended with A3 e. |
| `llr_23_markdown_docs.5` | Repeated the standalone format-neutral tool clause that `llr_22_man_pages.3` states since the pass-3 merge. | Reworded to its own content (Markdown input channels: stdin pipe or dump file; output as files or one stream), with a cross-reference to `llr_22_man_pages.3`. Decision extended; nothing deleted. |
| `llr_20_shell.4` | "through the Result pattern, without raising an exception", which the code contradicts (`exception when others => Diag.Append`, CONOPS C1). | Observable behavior only: the failure is reported as a diagnostic naming the variable, and the malformed value is not discarded silently. |
| `llr_10_constrained_strings.yaml:4-8` | Header comment named the non-existent umbrella `hlr_3_cli_validation.11`. | It now names the actual parents: `hlr_3_cli_validation.2`, `.4` and `.8`. |

No statement deleted and no id shifted, so no `--@covers` retag.

## B. Consistency sweep

### B1. Statement ids in prose

| Location | Inconsistency | Fix |
|---|---|---|
| `docs/**/*.md`, `STATUS.md`, `AGENTS.md`, `README.md`, `requirements/README.md`, `libs/*/src` comments | Before this pass, the only citations outside the generated map were `requirements/README.md:206` → `hlr_1_cli_commands.4` (the hooks umbrella, as intended). Code comments cite no statement id, only `@relation` legacy tags, which were left alone. No shifted id was cited in prose. | None needed. Ids added in this pass (guide, features, STATUS) all resolve (gate 5). |

### B2. arc42 (`docs/architecture/`)

| Location | Inconsistency | Fix |
|---|---|---|
| `03-building-blocks.md` layer box | "Applicative pattern (ADR-0002)". | Removed. |
| `03-building-blocks.md` block table | CLI row cites ADR-0002. | ADR-0007, ADR-0013. |
| `03-building-blocks.md` layer box + Layer Dependencies table | "SPARK Level: Gold/Silver" per layer. | ADR-0003 ladder: AoRTE everywhere; Gold for designated units (lexer) in Parsing; Foundation "proved per crate". Added a paragraph on the ladder and KI-039. |
| `03-building-blocks.md` layer box | "Requirements: FUNC-CMD-*, FUNC-PARSE-*, FUNC-VAL-*" as live. | Points at `requirements/hlr/hlr_1_cli_commands.yaml` and `hlr_3_cli_validation.yaml`. |
| `03-building-blocks.md` block table | Style and Reflow "Future"; no Docgen row. | Style and Reflow "Implemented" (roadmap STYLED-OUTPUT, TEXT-REFLOW done); Layout, Prompts and Progress marked pending; Docgen row added (ADR-0024/0025/0028). |
| `03-building-blocks.md` `Aclida.CLI.Context` snippet | By-name `Get_Argument_Ref` / `Has_Flag` / `Get_Flag_Count`. `Execution_Context` was shown as limited private; it is a record (`aclida-cli-context.ads:207`). | Captured-handle pattern taken from `hello_world` (`Strings.Create_Argument`, `Args.New_Flag`, `Strings.Get_Value`, `Is_Set`), with the real context surface (`Get_Command_Path`, `Get_Exit_Code`, `Set_Error`, metadata). |
| `03-building-blocks.md` `Root_Command` snippet | `String` parameters; `Add_Subcommand (Cmd : Command_Access …)`. | `String_Type` and the `Handler` parameter of `New_Root_Command`; `Cmd : in out Aclida.CLI.Command.Command` (`root_command.ads:149,975`). |
| `04-runtime-view.md:59,76,88,99` | "SPARK Gold" on every phase. | Lexer "SPARK Gold unit, ADR-0003"; the other phases "AoRTE target". Box widths kept. |
| `04-runtime-view.md` § SPARK Verification Boundaries | "Phase 7.7, 590+ tests"; Gold claimed for parser, constrained types and Results. | Section rewritten on the ADR-0003 ladder (Gold units owned by Track 3, AoRTE blanket, non-SPARK parts, hygiene rule), plus KI-039. |
| `04-runtime-view.md` § Context Propagation | `context.Get_Option("verbose")` and other by-name lookups. | Captured handles (`Verbose_Flag.Is_Set`, `Strings.Get_Value (Branch_Opt)`), with a pointer to ADR-0015 and the example. |
| `01-context.md:57` | "formal correctness proofs (SPARK Gold level per ADR-0003)". | Ladder wording. |
| `01-context.md` interfaces | "Config Files: JSON, YAML, TOML" vs ADR-0017 (no bundled parsers). | "Any format, through embedder-supplied value providers (ADR-0017)". |
| `01-context.md` § Scope | "Phases 1-7.7", "590+ tests", "Phase 8"; env mapping, completion and config listed as future. | Phase labels removed; implemented list brought up to date; future = roadmap T4; pointer to `STATUS.md`. |
| `README.md` (arc42) | "Requirements: `../requirements/`" pointed at the `.sdoc` lineage. | Points at `requirements/` EARS yaml; legacy UIDs in arc42 labelled as lineage, resolved through the migration map. |
| ADR numbers and statuses cited in arc42 | Checked against `docs/adr/README.md`. | All resolve; the only stale basis was 0002. |

### B3. Guide (`docs/guide/**`, `docs/guides/*.md`, sub-agent; spot-checked)

| Location | Inconsistency | Fix |
|---|---|---|
| `guide/README.md`, `tutorials/README.md`, `how-to/README.md`, `explanation/README.md`, `reference/README.md`, `reference/api-command.md`, `tutorials/01-getting-started.md:54`, `how-to/{man-pages,markdown-docs,shell-completions,validate-input}.md` | 57 links to pages that were never written (tutorials 02–06, most how-to/reference/explanation pages, `customize-help.md`). | Plain text marked "(planned)". `reference/api.md` was retargeted to the existing `reference/api-command.md`. |
| `how-to/markdown-docs.md` | Sample output link `myapp-config-get.md` was live. | Wrapped in a code span. |
| `how-to/man-pages.md`, `markdown-docs.md`, `shell-completions.md` | Legacy UIDs (`REQ-MAN-008`, `FUNC-MAN-004`, `REQ-IRJSON-008`, `FUNC-MKDN-*`, `REQ-MKDN-*`) and `.sdoc` links written as live. | EARS ids taken from each statement's `meta.legacy`. Spot-checked: `llr_22_man_pages.4` = FUNC-MAN-004 and `.28` = REQ-MAN-008. The `.sdoc` links now point at `requirements/llr/*.yaml`, with the `.sdoc` labelled lineage only. |
| `explanation/design-philosophy.md` | "SPARK" claim without the ladder; "Fluent API"; a 3-line `Create(…).Add_Argument(…)` example; "depends only on the standard library"; "error handling uses Ada exceptions"; "borrowed the Applicative pattern". | Ladder wording; captured handles (ADR-0015); example rewritten on `New_Root_Command` + `Add_Option` (as in `hello_world`); dependencies justified by ADRs; Result pattern (ADR-0010); applicative = never built (ADR-0002 superseded). |
| `explanation/README.md` | "Applicative Pattern" and "Builder Pattern" entries described APIs that do not exist. | Retitled as planned pages: "Why Not an Applicative Parser" and "Root Command Registration". |
| `docs/contributing/diagnostic-messages.md` | ADR-0030/0031 references checked. | No change. |

### B4. Tech specs (`docs/tech-specs/*.md`, Status line only; sub-agent, reviewed)

Each spec was matched to a roadmap feature by `doc_refs`, slug or title. The roadmap is read from the main checkout because it is git-ignored here.

| Specs | Inconsistency | Fix |
|---|---|---|
| category-descriptions (CMD-CATEGORIES), cmd-prerequisites, command-shortcuts, conflict-resolution-strategy (CONFLICT-RESOLUTION), constrained-strings, delimiter-operand-dispatch, env-prefix-runtime-binding, environment-variable-mapping (DEF-VAL-ENV), execution-context-narrow, exit-code-declaration, handler-captured-arg-access, help-pipeline-redesign, help-topics, help-variadic-indicator, hook-points, i18n (I18N-LOCALIZATION), man-page-generation (MAN-PAGE-GEN), markdown-doc-generation (MARKDOWN-DOC-GEN), option-occurrence-policy, pluggable-value-providers (CONFIG-PLUGGABLE-PROVIDERS), project-config-constants, shell-completion-polish (SHELL-COMP-POLISH), styled-output and styled-output-v2 (STYLED-OUTPUT), text-reflow, typed-env-vars, validation-callback-arg-ref — 27 specs | Feature `done` in the roadmap; Status read Draft or Approved. | `**Status:** Implemented (roadmap <ID> done)`. markdown-doc-generation keeps "2026-10-03 additions Draft". |
| command-ir-json-dump | Already "Implemented". | Unchanged. |
| terminal-layout, v3-terminal-layout | TERMINAL-LAYOUT is pending; both say Draft. | Unchanged (consistent). |
| enum-value-descriptions, diagnostics, run-injected-sinks, option-value-surface, help-styles-defaults, unified-defaults-config, unknown-parameter-handling, ki-014/016/017/024 | No roadmap feature matches (enum-value-descriptions is not ENUM-TYPE, which covers the basic enumeration type). | Unchanged (Deviation 3; Handoffs). |

### B5. `docs/AGENTS.md`

| Location | Inconsistency | Fix |
|---|---|---|
| STRUCTURE | "13 ADRs"; "requirements/ StrictDoc, 77 formal requirements". | 35 ADRs; `../requirements/` EARS yaml; `docs/requirements/` `.sdoc` = lineage; `tech-specs/` row added. |
| KEY ADRs | 0003 "SPARK Gold target for core"; 0006 without anystrings; 0015 missing. | 0003 ladder; 0006 `anystrings`; 0015 captured handles added. |
| CONVENTIONS | "UID format FUNC-CMD-001"; "31/53 (Phase 7.7)". | EARS ids, with legacy UIDs as lineage through the map; current state → `STATUS.md`. |

### B6. ADRs and other docs

| Location | Inconsistency | Fix |
|---|---|---|
| `docs/adr/template.md:3` | Placeholder link `[ADR-XXXX](XXXX-example.md)` was broken. | Plain text `ADR-XXXX`. ADR decisions untouched. |
| `docs/features.md` | Scope cites "StrictDoc requirements" as live. Hooks row says `On_Pre_Parse` "modify raw argument vector" (contradicts A3 c), Draft. `On_Validation_Success` Draft; multi-format export "Partial / stubbed". i18n "placeholder, Draft". Variadic ellipsis Approved (HELP-VARIADIC-INDICATOR done). Style/reflow "planned `libs/console`". "SPARK Gold target"; ADR-0002 listed as live; backend list without `vss`. | EARS + lineage note. Contradicted rows removed or set Implemented through docgen (ADR-0023/24/25). Planned table = `llr_3_hooks_backlog.2` + T4 layout/prompts/progress. Ladder wording; 0002 tombstone; `vss` added; summary updated. |

## C. STATUS.md and AGENTS.md

| Location | Inconsistency | Fix |
|---|---|---|
| `STATUS.md` | Phase 7.5–12 tables, StrictDoc summary, 2026-10-06 Track 0 block. | Rewritten, dated 2026-10-07. Sections: what Aclida is; spine; campaign tracks (Track 1 at its final gate, code branch pending merge, Tracks 2/3 not started, Track 2 queue, post-merge follow-ups); roadmap (counts + pending by tier); tests and proof; requirements and ADRs; blockers (CI Text_IO job, KI-039); authoritative sources. |
| `AGENTS.md` header/OVERVIEW | "Generated 2026-09-23 / Commit / Branch main"; "Ada 2012+". | Generation line kept, plus "Facts refreshed: 2026-10-07"; Ada 2022 (`llr_39_nfr.5`). |
| `AGENTS.md` STRUCTURE | cli "99 src files — 54 .ads; 1302 tests across 93 test files"; "23 example apps"; style/reflow/aclida_terminal "skeleton"; no `docgen`; no root `requirements/`; "23 ADRs"; `docs/requirements` "StrictDoc formal requirements". | 118 src / 63 .ads, 1938 tests, 165 test source files; 25 example apps; style 172 / reflow 82 / aclida_terminal 28 tests; layout skeleton; `docgen` (310 tests) added; root `requirements/` (688 statements); 35 ADRs; `.sdoc` lineage; `tech-specs/` row. |
| `AGENTS.md` WHERE TO LOOK | "1302 existing"; "23 existing" ADRs. | 1938; 35. |
| `AGENTS.md` SPARK line | "Gold target for core, 77 lexer proofs verified". | ADR-0003 ladder; per-crate proof; KI-039. The "77" figure was dropped because it was not re-verified. |
| `AGENTS.md` backend list | Four back ends, "all four". | Adds `vss` and `custom` (`aclida_cli.gpr:14`): "every back end". |
| `AGENTS.md` NOTES | "57/79, next EXIT-CODE-DECLARATION, chain …"; "terminal stack crates are skeletons". | 67/81 (11 pending, 3 skipped), no `next`, pending list; campaign tracks line; style and reflow implemented, layout skeleton. § Feature workflow, § Commands and the signoff rules are untouched. |

Where the numbers come from:
- **From the packet** (orchestrator runs): the test counts and the proof facts.
- **Roadmap**: `tools/roadmap.ts stats`, `list --status pending`, `next` (exit 3), `list --tier 4 --status done` and `list --status skipped`, all run read-only from the main checkout.
- **Corpus counts**: `gmake validate-reqs` in this pass. 688 = the packet's 687 + the new backlog statement.
- **File counts**: `ls libs/cli/src/*.ad[sb]` (118), `*.ads` (63), `libs/cli/tests/src/*.ad[sb]` (165), `libs/cli/examples/*/alire.toml` (25), `ls docs/adr` (35).
- **Back ends**: `aclida_cli.gpr:14`.

## Deviations

1. **`llr_3_hooks_backlog.2` covers six points, not four.**
   - The packet's list ends with "and any other point where the code ends the run on rejection — check". The handler points do end the run on `Error`, with status 1 rather than the usage code.
   - The statement therefore lists them too, and its decision records today's codes.
   - The human may narrow it to the four usage-code points (Handoffs).
2. **The source of `backlog.2` is in the decision text, not a `source:` key.** LLR statements carry `parent_req`, not `source` (`requirements/README.md` § Layers). It is `origin: synthesized` like the K12 backlog statement.
3. **Tech-spec Status edits reverted.**
   - The sub-agent also set 10 specs to "Implemented (code present)" on code evidence alone, with no roadmap feature: diagnostics, run-injected-sinks, option-value-surface, help-styles-defaults, unified-defaults-config, unknown-parameter-handling, ki-014/016/017/024.
   - It also mapped enum-value-descriptions to ENUM-TYPE by title, but ENUM-TYPE is the basic enumeration feature.
   - All 11 were restored from HEAD: the packet scopes B4 to specs "whose feature is done in the roadmap".
4. **`docs/features.md` was edited, though it is not named in B.** It stated the very argv-rewriting contradiction A3 c resolves, plus several statuses the roadmap contradicts. Only the contradicted rows changed; a full refresh is a handoff.
5. **Guide "(planned)" de-linking.** Gate 4 required no broken link. 57 links to pages that were never written became plain text rather than stubs. One link was retargeted (`reference/api.md` → `api-command.md`).
6. **The link checker skips code spans.** `tech-specs/markdown-doc-generation.md:470` shows a Markdown link inside a ``` `` ``` code span as a sample. It is not a live link, so the checker ignores multi-backtick spans.
7. **Proof line in STATUS.** Only reflow and layout are stated as proving (orchestrator fact). For the other crates, STATUS quotes the `tools/prove.sh` header and says it was not re-run.

## Handoffs

**Human (decisions)**
- `llr_3_hooks_backlog.2` scope: keep the handler points (`On_Pre_Handler` / `On_Post_Handler` `Error` → status 1 today) inside the hook-rejection status, or narrow it to the four usage-code points.
- `terminal-layout.md` vs `v3-terminal-layout.md`: two Draft specs for one pending feature. Mark one superseded.
- Specs with no roadmap feature, whose Status lines still say Draft or Approved though code exists: the 11 listed in Deviation 3. Decide whether to mark them implemented, or attach them to roadmap features.
- `help-pipeline-redesign.md` ~847: an amendment paragraph says "Status remains Approved" under the now-Implemented header. That is spec body, so it was not edited.
- No CONOPS change is needed: A3 b is covered by CONOPS §4.2 as written.

**Track 2 (code)**
- A3 b remediation, as already queued: a declared hook-rejection exit status, then promote `llr_3_hooks_backlog.2`.
- **Hook `Error` message dropped.** At `On_Initialize`, `On_Pre_Parse`, `On_Post_Parse` and `On_Validation_Success`, an `Error` result's message is discarded: `Error_Msg` is returned but no diagnostic is emitted (`root_command.adb:5246,5262,5712,6179`). `llr_3_hooks.4` says `Error` aborts "with a diagnostic message". Either emit it, or narrow `.4`. Not changed here: wording, or a code defect, needs a decision.
- **`tech-specs/hook-points.md:416`** (body, open question) still discusses passing a mutable argv to `On_Pre_Parse` hooks. Superseded by A3 c; annotate it when the spec is next touched.

**Docs rework (beyond renames)**
- **The guide documents a fluent API that does not exist.** It uses `Create`, `.Add_Argument`, `Integer_In_Range`, `Aclida.Validators`, `Execute_With_Args` and exceptions with `CLI_Error`. Rewrite against `Root_Command` and the captured handles; reference apps are `hello_world`, `showcase_app`, `validation_app` and `relationships_demo`. Affected:
  - `tutorials/01-getting-started.md:42,117`, including the by-name `Ctx.Get_Argument ("name")` (ADR-0015);
  - `reference/api-command.md`, the whole file;
  - `how-to/validate-input.md:17-153`.
- **`docs/features.md`**: a full refresh against the roadmap and the corpus. Rows still cite legacy UIDs as live, and this pass fixed only the contradicted rows.
- **arc42**:
  - `03-building-blocks.md` package tree and `Aclida.CLI.Arguments` snippet: not re-verified against the current `.ads` (e.g. `String` vs `String_Type` getters).
  - `04-runtime-view.md` "Config File: ~/.myapp/config.yaml" box: config comes through value providers (ADR-0017).

**Post-merge (A3, unchanged)**
- After both merges: re-run `gmake trace-check`, promote `llr_36_reflow_ansi_backlog.1`, and retag the five `PENDING-REQ` reflow tests.

## Files

`git status --short`:
- `AGENTS.md`, `STATUS.md`, `docs/AGENTS.md`, `docs/features.md`;
- `docs/adr/template.md`;
- `docs/architecture/{01-context,03-building-blocks,04-runtime-view,README}.md`;
- 12 files under `docs/guide/**`;
- 27 `docs/tech-specs/*.md` (one line each);
- `docs/requirements-migration-map.md` (regenerated);
- `requirements/llr/{llr_3_hooks,llr_10_constrained_strings,llr_20_shell,llr_23_markdown_docs,llr_39_nfr}.yaml`, `requirements/backlog/llr/llr_3_hooks_backlog.yaml`;
- this report.

No `libs` file, no CONOPS, no signoffs, no waivers, no `.sdoc`.
