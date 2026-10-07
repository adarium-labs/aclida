# Track 1 pass-2 — ADR consolidation report

Applies `staleness-map.md` §1 and the A1 answers of `questions.md` to
`docs/adr/0001`–`0035` and `docs/adr/README.md`. Every finding of
`pass1-adr.md` § Findings was re-checked against the code before editing.
Only `docs/adr/` and this report changed. Nothing was committed.

## Header conventions applied

- `* Status:` holds exactly one of: `proposed`, `accepted`,
  `accepted, partially superseded`, `deprecated`, `superseded`. The README
  lists this vocabulary and has a new "Links between ADRs" section.
- In-place amendments are dated on the `* Date:` line
  (`<date>; amended YYYY-MM-DD (topic)`), so the Status value stays a pure
  vocabulary term that matches the index.
- Link lines come right after `* Date:`, in the order `Supersedes`,
  `Superseded by`, `Amends`, `Amended by`, `Extends`, `Extended by`. Each
  target names the point concerned. Every link is reciprocal.
- Superseded rules keep their text, with a one-line
  `> Superseded by ADR-00xx §y: …` annotation at the rule.
- Each lineage `.sdoc` reference reads
  `lineage: docs/requirements/….sdoc (live: requirements/llr/<file>.yaml)`.
  The live container was found through `meta.legacy_file`.

## Link graph (header lines, all reciprocal)

| From | Relation | To (point) |
|---|---|---|
| 0007, 0013 | Supersedes | 0002 (parsing / command definition) |
| 0021 | Amends | 0008 (integration path) |
| 0026 | Extends | 0014 (completion polish) |
| 0025 | Supersedes | 0024 (`aclida-man` binary name, packaging) |
| 0028 | Supersedes | 0024 (rule 2, argv surface), 0025 (rule 3) |
| 0029 | Amends | 0028 (point 5) |
| 0030 | Supersedes | 0029 (§2 error-message wording) |
| 0030 | Amends | 0007 (per-level classification, token spans), 0012 (per-level mode), 0028 (point 5) |
| 0030 | Extends | 0027 (`Tr_Text`, msgctxt) |
| 0031 | Supersedes | 0029 (§1 optional values / min-0 arity, delimiters) |
| 0031 | Amends | 0028 (point 5) |
| 0033 | Supersedes | 0023 (point 1, 1024 arity, `aclida-1` envelope, topic encoding), 0024 (`aclida-1` marker) |
| 0033 | Amends | 0032 (IR inheritance key) |
| 0034 | Amends | 0033 (§9) |
| 0035 | Extends | 0033 (dialect), 0024 (renderers read the IR) |

## Per-ADR edits

| ADR | Disposition | Edits applied (short) | Evidence re-checked |
|---|---|---|---|
| 0001 | keep | none | — |
| 0002 | retire | Body replaced by a tombstone: `superseded`, `Superseded by: ADR-0007 (parsing), ADR-0013 (command definition)`, "never implemented", and what was built instead | `libs/cli/src/aclida-cli-parsing-parser.ads:17-23`; `libs/cli/src/aclida-cli-commands-root_command.ads` (`New_Root_Command`) |
| 0003 | keep+fix (amend, Q-A4) | Decision rewritten as a ladder: AoRTE/Silver is the blanket target on `libs/cli`; Gold applies to designated core units, lexer first, with the unit list owned by Track 3. Original Gold wording kept and marked replaced. Hygiene rule added: no `pragma Assume` / `Annotate … Assume`. New "Current State" section: per-crate proof (`tools/prove.sh`); six crates pass; `libs/cli` has ~600 legality errors (KI-039). Live HLR/LLR refs added. Date amended 2026-10-06 | `tools/prove.sh`; `docs/known-issues.md` KI-039; `docs/plans/2026-10-05-pre-release-verification.md` § Track 3; `requirements/backlog/{hlr/hlr_13,llr/llr_39}_nfr_backlog.yaml` |
| 0004 | keep+fix | API sketch replaced by real signatures: `Conflict_Strategy`, `Option_Result`, `Get_Option (Ctx, Name, Strategy)`, `Get_Local/Parent/Root_Option`, `Get_Option_Chain`, root setter. Related links to 0015 (sanctioned by-name exception) and 0029 | `libs/cli/src/aclida-cli-context.ads:46-51,308-390`; `aclida-cli-command-options.ads:89-93`; `aclida-cli-commands-root_command.ads:774,782` |
| 0005 | keep+fix | Tree redrawn from `ls libs`: common, docgen and aclida_terminal added; prompts, progress and root `examples/` removed. Real `meta/aclida/alire.toml` shown | `ls libs`; `meta/aclida/alire.toml` |
| 0006 | keep+fix (rewrite, Q-A3) | Outcome and implementation notes rewritten around `anystrings` and the `STRING_TYPE` build switch (six choices, default `standard` = `Unbounded_String`). "Interface, not implementation" rationale kept. One paragraph on the dropped generic-signature-package option. Date amended | `libs/cli/aclida_cli.gpr:13-15`; `libs/common/src/aclida-containers-string_vectors.ads:21`; `libs/cli/alire.toml` |
| 0007 | keep+fix | `Supersedes: ADR-0002 (parsing)`; `Amended by: ADR-0030`. `Depends on: ADR-0002` and the parser-as-data / optparse-applicative wording removed. Amendment note at the lexer contract (`Tokenize_Args_Leveled`, token `Loc`/`Level`) | `libs/cli/src/aclida-cli-parsing-lexer.ads`; `aclida-cli-parsing-tokens.ads`; ADR-0030 § classification per level |
| 0008 | keep+fix | `Amended by: ADR-0021`. `Scan_Integer` replaced by the real path: `Radix_Literals.Parse` → `Vaton.Number` → dispatch on `Number_Kind`. Vaton URL corrected. Gold wording aligned to 0003 | `libs/common/src/aclida-conversion.adb:11-45`; Alire index `vaton` |
| 0009 | keep+fix | Families renamed to `Aclida.CLI.Types.Constrained.<Family>`. Booleans and Strings added. Fixed-point example made legal for `delta <>` | `libs/cli/src/aclida-cli-types-constrained-*.ads` |
| 0010 | keep+fix | Sketch replaced by the `functional` crate instantiation (`subtype Result is Impl.Result`, `Success`/`Failure`/`Is_Success`). Gold wording aligned | `libs/common/src/aclida-results.ads:25-139`; `libs/common/alire.toml` |
| 0011 | keep+fix | `Environment_Variable` added to the hierarchy, with its own section. `Nullable_Argument_Access` / not-null `Argument_Access` snippet; example array made a legal aggregate | `libs/cli/src/aclida-cli-arguments.ads` (`:151,156,1169`) |
| 0012 | keep+fix | `Amended by: ADR-0030`. "Two modes" now "several modes"; new section on the per-level mode (`Tokenize_Args_Leveled`), which `Run` uses | `aclida-cli-parsing-lexer.ads`; `aclida-cli-commands-root_command.adb` |
| 0013 | keep+fix | `Supersedes: ADR-0002 (command definition)`. Table of built-in subcommands (help, version, completion, `__complete`, `__dump-registry`, shortcut) with their ADRs. Argv and sink `Run` overloads | `aclida-cli-commands-root_command.ads/.adb` |
| 0014 | keep+fix → accepted (Q-A2) | Status `accepted`; `Extended by: ADR-0026`. Protocol: `__complete -- <words…>`, with the cursor in `ACLIDA_COMP_CWORD` and the shell in `ACLIDA_COMPLETE_SHELL`. Provider snippet uses `Set_Completion_Provider` / `Set_Value_Hint` | `aclida-cli-completion-shells-bash_backend.adb` (+ zsh/fish/pwsh); `aclida-cli-arguments.ads` (completion support) |
| 0015 | keep+fix → accepted (Q-A2) | Status `accepted`. Transition and legacy-surface text rewritten as done (EXECUTION-CONTEXT-NARROW landed). Records the one sanctioned by-name exception: the level-aware `Get_Option` / `Get_Local_Option` family (ADR-0004), until LEVEL-AWARE-CAPTURED-OPTIONS | `libs/cli/src/aclida-cli-context.ads`; `docs/tech-specs/execution-context-narrow.md` |
| 0016 | keep | none | — |
| 0017 | keep+fix | `shell.sdoc` labelled as lineage (live `llr_20_shell.yaml`) | `requirements/llr/llr_20_shell.yaml` |
| 0018 | keep+fix | Removed getters footnoted. `XXX(t3)` follow-up closed for the library. Backend list aligned (5 + `custom`) | `libs/cli/aclida_cli.gpr`; `git grep 'XXX(t3)' -- libs` |
| 0019 | keep+fix → accepted (Q-A7) | Status `accepted`; implementation dates and commits moved to the Date line. Deferred / `Program_Error` passages rewritten as done. New "Amendment 2026-10-06" section with exactly two exception classes to the Text_IO ban (Float_IO image rendering; docgen file I/O) and the allowlist rule. `Style.Render` survives as `aclida_style` public API (FUNC-STYLE traced; KI-039 overload; help path still calls it); porting the help path to spans is an open follow-up. Stale follow-ups closed | `libs/aclida_terminal/src/aclida-terminal.adb`; `scripts/check-no-ada-text-io.sh`; `aclida-cli-types-constrained-{floats,fixed_point}.adb`; `libs/docgen/src/aclida_docgen-writer.adb`; `libs/style/src/aclida-style.ads:511-613`; `docs/known-issues.md:366-382`; `aclida-cli-command.ads:306,310` |
| 0020 | keep+fix | Point 10 rewritten: the provider roots are tagged types, so they compose by containment; the illegal example is quoted as history. Line refs replaced by names. Lineage labels | `aclida-cli-value_providers.ads`; `aclida-cli-shortcuts.ads`; `aclida-cli-commands-root_command.ads` |
| 0021 | keep+fix (Q-A8) | `Amends: ADR-0008 (integration path)`. Pruning paragraph replaced by the rule: only `aclida-conversion.adb` `with`s Vaton/Radix_Literals; `aclida_style` compiles `../common/src`; so `aclida_common` and `aclida_style` declare both crates, and every other crate gets them transitively. `existing/` link replaced by a local-only reference to the radix_literals README | `libs/style/aclida_style.gpr:8`; `libs/*/alire.toml`; grep `with Vaton` / `with Radix_Literals` |
| 0022 | keep+fix | `help-topics.sdoc` labelled as lineage (live `llr_13_help_topics.yaml`); "band" → "ban" | `requirements/llr/llr_13_help_topics.yaml` |
| 0023 | supersede-partial | Status normalized; `Superseded by: ADR-0033 (…)` now lists the field names, 1024 arity, `aclida-1` envelope and topic encoding. Inline annotations at point 1, the envelope and the topic line | `aclida-cli-command-serialization.ads:201`, `.adb:1612`; `libs/docgen/src/aclida_docgen-json_reader.adb:2648-2653` |
| 0024 | supersede-partial | `Superseded by: 0025, 0028, 0033`; `Extended by: 0035`. Annotations at rule 2 (argv surface; `aclida-1` marker), the `aclida-man` recipe (now `aclida-doc --format`) and the Context marker | `libs/docgen/aclida_docgen.gpr:20`; `libs/docgen/src/aclida_docgen-command.ads:43-46` |
| 0025 | supersede-partial | `Supersedes: 0024`; `Superseded by: 0028 (rule 3)`. Annotations at rule 3 and at the earlier driver. Crate resolved as `libs/docgen`, binary `aclida-doc`. Lineage label | `libs/docgen/aclida_docgen.gpr:20`; `libs/docgen/scripts/check_no_coupling.sh` |
| 0026 | keep+fix | `Extends: ADR-0014`. Lineage label. Historical context `:21-27` left as is | `requirements/llr/llr_20_shell.yaml` |
| 0027 | keep+fix | `Extended by: ADR-0030`. Lineage label. `Format_Suggestions` duplication marked resolved | `aclida-cli-errors.ads:307`; `aclida-cli-i18n-call_sites.ads:147` |
| 0028 | fold-in | Header Notes converted to `Amended by: 0029, 0030, 0031 (point 5)`; their prose moved to a dated, attributed "## Amendments" section. The 2026-10-01 amendment attributed to 0030. `Supersedes: 0024 (rule 2), 0025 (rule 3)`. Links complete. Lineage labels | `docs/adr/0030-…:124-126`; `docs/adr/0031-…:508` |
| 0029 | supersede-partial | KI-017 amendment moved to the Date line. `Superseded by: 0030, 0031`; `Amends: 0028 (point 5)`. Annotations at §1 (min-0 / optional values), the no-delimiter text and §2 (message wording). `Occurrence_Policy` snippet now shows `Occurrence_Declaration` / subtype | `aclida-cli-occurrences.ads:65-76`; `aclida-cli-arity.ads:225`; `aclida-cli-arguments.ads:296`; `root_command.adb:4971` |
| 0030 | keep+fix | 2026-10-01 amendments on the Date line. `Supersedes: 0029`; `Amends: 0007, 0012, 0028`; `Extends: 0027`. Note at the per-level classification. Links | `aclida-cli-parsing-lexer.ads:209`; `aclida-cli-i18n-call_sites.ads:147` |
| 0031 | keep+fix | 2026-10-02 ergonomics amendment on the Date line. `Supersedes: 0029 (§1)`; `Amends: 0028 (point 5)` | `aclida-cli-arity.ads:225,258`; `aclida-cli-arguments.ads:269,296` |
| 0032 | keep+fix | `Amended by: ADR-0033 (§6)`. Annotation at `x-aclida-inheritable` (now `recursive`). Lineage label | `aclida-cli-command-serialization.adb:1264-1266`; no `x-aclida-inheritable` in code |
| 0033 | fold-in | `Supersedes: 0023, 0024`; `Amends: 0032`; `Amended by: 0034 (§9)`; `Extended by: 0035`. Related bullets expanded | `docs/adr/0033-…:192-200` |
| 0034 | keep+fix | `Amends:` line normalized. Lineage label (live `llr_9_val.yaml`) | `requirements/llr/llr_9_val.yaml` |
| 0035 | keep+fix | Header already conformant; reciprocals added in 0024 and 0033. Lineage label (live `llr_14_doc_facts.yaml`) | `requirements/llr/llr_14_doc_facts.yaml` |
| README | index | Status column realigned (0002 `superseded`; 0014, 0015, 0019 `accepted`; 0023, 0024, 0025, 0029 `accepted, partially superseded`). Vocabulary adds `accepted, partially superseded`. "Links between ADRs" section added | gate script (below) |

## Deviations

- **ADR-0028 → 0024/0025 relation type.** The packet asked for
  `Amends: ADR-0024 (rule 2), ADR-0025 (rule 3)` in 0028. It also asked for
  0024 and 0025 to be `accepted, partially superseded`, with ADR-0028 named
  in their `Superseded by:` lines (approved table, pass1 F 0024-1 / 0025-1).
  `Amends` and `Superseded by` cannot both hold and stay reciprocal, so 0028
  says `Supersedes: ADR-0024 (rule 2, for the argv surface), ADR-0025 (rule 3)`.
  The rule was overturned, not refined, so this matches the approved table.
- **ADR-0014 "Refined by: ADR-0026" and ADR-0024 "Refined by: ADR-0025"**
  (pass1) were written as `Extended by:` and `Superseded by:`, because
  `Refined by` is outside the A1 vocabulary.
- **ADR-0019, SPARK posture.** The body of `Aclida.Terminal` is still
  `SPARK_Mode => Off` package-wide (`aclida-terminal.adb:18-19`). The ADR
  states this and keeps the lift as an open follow-up. It does not claim the
  lift happened.
- **ADR-0018, `XXX(t3)`.** There are zero markers in `libs/*/src`, so the
  follow-up is closed for the library. Nine markers remain in example handlers
  (`libs/cli/examples/{hook_points,showcase_app,telemetry_hook}`), and the ADR
  says so.
- **ADR-0029 F2 nuance.** A min-0 option arity is still rejected after
  ADR-0031. It is now rejected by the `Option_Arity` type, not by a factory
  precondition. The annotation says this and does not claim min-0 became legal.
- **Edits beyond the findings, each checked in the code:**
  - 0009: the fixed-point example `delta 0.01 digits 10` is a decimal type,
    which cannot match `delta <>`, so it was replaced.
  - 0011: the example array was made a legal aggregate under not-null
    `Argument_Access`.
  - 0008: the Vaton URL was corrected.
  - 0007: optparse-applicative was dropped from the inspiration links,
    since it inspired 0002, not the lexer split.
  - 0014: flow step 2 was also corrected, because the cursor travels in
    `ACLIDA_COMP_CWORD`.
- **ADR-0023 "1024 arity convention"** appears only in the header; there is
  no body rule to annotate. The `x-aclida-topic` → `topic` migration example
  in point 3 is kept as an illustration.
- No finding was rejected as wrong on re-check.

## Handoffs (outside pass-2 scope — not edited)

- **Code task (`fix/ci-green-code-findings`)**
  - ADR-0019 states the allowlist rule of `scripts/check-no-ada-text-io.sh`:
    exactly the floats, fixed_point and docgen writer units. The script has
    no allowlist yet and fails today on those units and on
    `libs/docgen/src/aclida_docgen_main.adb:92`. That usage output has to move
    to `Aclida.Terminal`.
  - ADR-0021 states that only `aclida_common` and `aclida_style` declare
    `vaton`/`radix_literals`. The direct declarations (and pins) in
    `libs/{cli,reflow,layout,aclida_terminal}/alire.toml` must be removed for
    the text to hold.
- **Code comments (code task or Track 2)**
  - `libs/aclida_terminal/src/aclida-terminal.ads:70-77` still says "body
    stub … raises Program_Error".
  - `libs/cli/src/aclida-cli-types-constrained-fixed_point.ads` header uses
    the illegal decimal example.
  - `libs/common/src/aclida-results.ads:22-23` says "SPARK Gold
    compatibility".
  - Port the help path from `Aclida.Style.Render` to `Terminal_Buffer` spans
    (open follow-up recorded in ADR-0019).
  - Nine example `XXX(t3)` markers: migrate them, or keep them as an example
    convention.
- **pass-3 (requirements)**
  - `requirements/backlog/hlr/hlr_13_nfr_backlog.yaml` item 4 and
    `requirements/backlog/llr/llr_39_nfr_backlog.yaml` item 13 still say "SPARK
    Gold" for core parsing/validation. Align them with the 0003 ladder,
    together with `hlr_13_nfr` / NFR-SPARK-001 (A1 Q-A4).
- **pass-4 (consistency sweep)**
  - arc42 still cites ADR-0002 ("Applicative pattern",
    `docs/architecture/03-building-blocks.md:175`) and labels every layer
    "SPARK Level: Gold" (`03-building-blocks.md:171,176,181`;
    `04-runtime-view.md:59,76,88,99`).
  - arc42 still shows banned by-name lookups
    (`04-runtime-view.md:356-360`; `03-building-blocks.md:323-327`).
  - Root `AGENTS.md`:
    - "SPARK: Gold target for core (ADR-0003)" → the ladder;
    - the STRUCTURE tree lacks `libs/docgen`;
    - the backend list lacks `vss` (and `custom`).
  - `docs/AGENTS.md`:
    - "13 ADRs" → 35;
    - "StrictDoc requirements" → EARS yaml;
    - "31/53";
    - the key-ADR table (0003 Gold, 0006 → anystrings).
  - Tech specs `execution-context-narrow.md`, `validation-callback-arg-ref.md`
    and `constrained-strings.md` still say `Status: Draft` although the
    features have landed.
- **Environment.** `tools/roadmap.ts` fails in this worktree:
  `existing/frameworks-analysis/roadmap.json` is absent (git-ignored). So
  0015's "landed" claims rest on the code and the tech specs, not on the
  roadmap.

## Gate results (re-run by the orchestrator)

A throwaway script (`/tmp/adr_gate.py`) checks gates 1–3. It verifies that
every Status is in the vocabulary and equals the index, that every header link
line has its reciprocal, and that every relative markdown link resolves. It
also flags any non-standard header bullet. Result: `ALL GATES OK`, 35 index
rows. Gate 4: there is no `proposed` status line in 0014/0015; 0002 is a
tombstone; 0003 contains the ladder. Gate 6: `git status --short` lists only
`docs/adr/*` and this report.
