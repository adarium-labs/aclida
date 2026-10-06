# Track 1 pass-1A — ADR staleness inventory (read-only)

Scope: `docs/adr/0001`–`0035`, checked against the code on branch
`track1-docs-cleanup` (base cf79393), `docs/architecture/`, `docs/known-issues.md`,
`docs/improvement-backlog.md` and the crates' `alire.toml`. No file other than
this one was edited. Line references are `path:line` as of this commit.
"Lineage `.sdoc`" means a pointer into the frozen `docs/requirements/**/*.sdoc`
baseline written as if it were the live corpus (live corpus:
`requirements/hlr|llr/*.yaml`; mapping: `docs/requirements-migration-map.md`).

## Summary

Counts per proposed disposition (35 ADRs):

| Disposition | Count | ADRs |
|---|---|---|
| keep | 2 | 0001, 0016 |
| keep+fix | 26 | 0003–0015, 0017–0022, 0026, 0027, 0030–0032, 0034, 0035 |
| fold-in | 2 | 0028 (from 0029, 0030, 0031), 0033 (from 0034) |
| merge-into | 0 | — |
| retire | 1 | 0002 |
| supersede-partial | 4 | 0023, 0024, 0025, 0029 |

No ADR is a pure amendment of another, so this pass proposes no `merge-into`.
Each amending ADR (0021, 0025, 0028, 0029, 0030, 0031, 0034, 0035) also records
its own decision, with its own options. Merges are left to the human
(questions Q5, Q6).

Five most important findings:

1. **ADR-0002 (applicative parser) was never built.** The parser reads tokens
   in sequence, and commands are declared through builders
   (`libs/cli/src/aclida-cli-parsing-parser.ads:17-23`). ADR-0007 and arc42
   (`docs/architecture/03-building-blocks.md:175`) still cite ADR-0002 as the
   basis of the parser.
2. **ADR-0003 (SPARK Gold) does not match reality.** `libs/cli` does not pass
   SPARK *legality*: about 600 errors, and proving it is deferred by decision
   (`docs/known-issues.md:396-413`, `tools/prove.sh:23`). arc42 labels every
   layer "SPARK Gold" (`docs/architecture/03-building-blocks.md:168-182`,
   `04-runtime-view.md:59-99`).
3. **ADR-0006 describes a design the code does not use.** It specifies a
   generic signature package. The code picks an anystrings backend at build
   time instead (`libs/cli/aclida_cli.gpr:13-15`, `with String_Types; use String_Types;`
   at `libs/common/src/aclida-containers-string_vectors.ads:21`). ADR-0006
   never names anystrings, even though ADR-0017/0018/0019 cite it as the
   anystrings ADR.
4. **Two ADRs are still `proposed` but in force.** ADR-0014 (completion) and
   ADR-0015 (no name/index lookups) are both implemented. The legacy
   `Ctx.Get_Argument`/`Get_Flag` are gone from
   `libs/cli/src/aclida-cli-context.ads`. ADR-0015 should record the one
   sanctioned by-name exception: the FUNC-PARSE-005 level-aware accessors at
   `aclida-cli-context.ads:355-390` (ADR-0004).
5. **The IR/docgen cluster (0023→0024→0025→0028→0033→0035) changes rules
   silently.** Its links mostly point one way: 0024 and 0025 do not say that
   0028 overturned their "no `Aclida.CLI.*` import" rule
   (`libs/docgen/src/aclida_docgen-command.ads:43-46`). ADR-0023 is superseded
   by 0033 beyond what its header admits (`aclida-1` and the `x-aclida-topic`
   encoding). ADR-0032's `x-aclida-inheritable` key was replaced by `recursive`
   (0033 §6) without a back-link. ADR-0019's own "Ada.Text_IO banned /
   `Style.Render` deleted" rules no longer hold in the code.

## Disposition table

| ADR | Title (short) | Header status | Index status | Proposed status | Links (in/out) | Disposition | Target | Rationale (≤2 sentences) |
|---|---|---|---|---|---|---|---|---|
| 0001 | Record architecture decisions | accepted | accepted | accepted | in: — / out: — | keep | — | Still true; MADR is in use. |
| 0002 | Applicative parser pattern | accepted | accepted | superseded (tombstone) | in: 0007 (depends-on) / out: — | retire | 0007, 0013 | Never implemented: the parser reads tokens in sequence and commands are declared by builders. Tombstone pointing at the architecture actually built. |
| 0003 | SPARK Gold for core | accepted | accepted | accepted (+ status note) | in: 0008, 0010, 0014, 0015, 0016, 0019, 0021, 0027 / out: — | keep+fix | — | Gold is the target, but `libs/cli` fails SPARK legality and its proof is deferred (KI-039). Add the current verification state and the per-crate proof scope of `tools/prove.sh`. |
| 0004 | Local-priority conflict resolution | accepted | accepted | accepted | in: 0029 / out: — | keep+fix | — | Implemented (`Conflict_Strategy`, `Set_Conflict_Strategy`), but the API sketch does not match the context accessors. Add the link to ADR-0015 (these accessors are the by-name exception). |
| 0005 | Mono-repo structure | accepted | accepted | accepted | in: 0019 / out: — | keep+fix | — | The tree and the meta-package dependencies are stale: common, docgen and aclida_terminal are missing, prompts/progress do not exist, and there is no root `examples/`. |
| 0006 | Generic string abstraction | accepted | accepted | accepted (rewritten outcome) | in: 0009, 0017, 0018, 0019, 0023, 0024, 0027 / out: — | keep+fix | — | The decision says "generic signature package". What was built is anystrings with a backend chosen at build time (`STRING_TYPE`). Rewrite the outcome and name anystrings (or see Q3). |
| 0007 | Separate lexer and parser | accepted | accepted | accepted | in: 0012, 0013, 0014 / out: 0002 | keep+fix | — | Holds, but depends on ADR-0002 (unbuilt). ADR-0030 added per-level classification without amending it. |
| 0008 | Vaton integration | accepted | accepted | accepted | in: 0009, 0021 / out: 0003, 0010 | keep+fix | — | Vaton is used through `Vaton.Number` behind `Radix_Literals.Parse`, not `Scan_Integer`. Missing forward link to ADR-0021. |
| 0009 | Generic constrained type system | accepted | accepted | accepted | in: 0011 / out: 0006, 0008 | keep+fix | — | Families are `Aclida.CLI.Types.Constrained.<Family>` child packages, not `Constrained_<Family>`. Booleans and Strings are missing. |
| 0010 | Functional Result types | accepted | accepted | accepted | in: 0008, 0016, 0017, 0020 / out: 0003, 0008 | keep+fix | — | The code wraps `Functional.Result` (`subtype Result is Impl.Result`, `Success`/`Failure`), unlike the self-contained record sketched in the ADR. Update the sketch. |
| 0011 | Polymorphic argument hierarchy | accepted | accepted | accepted | in: 0013, 0014, 0015, 0020, 0022 / out: 0009 | keep+fix | — | The hierarchy lacks `Environment_Variable` (ADR-0032 era). `Argument_Access` is now a not-null subtype of `Nullable_Argument_Access`. |
| 0012 | POSIX short-option compliance | accepted | accepted | accepted | in: — / out: 0007 | keep+fix | — | Holds. ADR-0030 added a third, per-level tokenization (`Tokenize_Args_Leveled`) without amending the "two modes" text. |
| 0013 | Root command entry point | accepted | accepted | accepted | in: 0014, 0022 / out: 0007, 0011 | keep+fix | — | Holds, but the built-in subcommand list (help, version) misses completion, `__complete`, `__dump-registry` and shortcut. `Run` has sink/argv overloads. |
| 0014 | Shell completion architecture | proposed | proposed | accepted | in: 0019, 0026 / out: 0007, 0011, 0013 | keep+fix | — | Fully implemented and polished (ADR-0026), yet `proposed`. The `--words`/`--cursor` protocol and the fluent-builder snippet are wrong. |
| 0015 | Ban name/index lookups | proposed | proposed | accepted | in: 0020, 0022, 0023, 0027, 0030, 0032, 0034, 0035 / out: 0003, 0011 | keep+fix | — | In force: the legacy accessors were removed (EXECUTION-CONTEXT-NARROW). Drop the "transition" text and record the level-aware by-name exception. |
| 0016 | Discriminated terminal width | accepted | accepted | accepted | in: 0019, 0030 / out: 0003, 0010 | keep | — | Matches `aclida-defaults.ads:71-102`. `Detect_Terminal_Width` is gone, as stated. |
| 0017 | Pluggable value providers | accepted | accepted | accepted | in: 0020 / out: 0006, 0010 | keep+fix | — | The API matches the code. Its only stale pointer is the lineage `.sdoc` reference written as if live. |
| 0018 | String_Type user-value getters | accepted | accepted | accepted | in: 0019 / out: 0006 | keep+fix | — | The getter table lists `Context.Get_Argument`/`Get_Raw_Argument`, which no longer exist. The `XXX(t3)` follow-up is done (0 markers). |
| 0019 | Terminal output abstraction | implemented (+commits) | implemented | accepted | in: 0030 / out: 0003, 0006, 0014, 0016, 0018 | keep+fix | — | `implemented` is not in the vocabulary. The body still says "deferred / raises Program_Error". Its "delete `Style.Render`" and "no Ada.Text_IO anywhere" rules are contradicted by the code. |
| 0020 | Provider pattern conventions | accepted | accepted | accepted | in: — / out: 0006, 0010, 0011, 0015, 0017 | keep+fix | — | Point 10's composition example is illegal Ada: both providers are tagged types, not interfaces. Its line references into `root_command.ads` are stale. |
| 0021 | Radix_Literals front-end | accepted | accepted | accepted | in: — / out: 0003, 0008 | keep+fix | — | Its claim that vaton was pruned from the satellite crates is false: every crate still declares vaton and radix_literals. The design link points into the git-ignored `existing/`. |
| 0022 | Explicit topic declaration | accepted | accepted | accepted | in: 0023 / out: 0011, 0013, 0015 | keep+fix | — | Implemented as written (`Mode_Topic`, `Make_Topic`, `Emit_Topic_Description`). Fix the lineage `.sdoc` reference and the "band" typo. |
| 0023 | Pivot-first IR export | accepted, partially superseded by 0033 | accepted | accepted, partially superseded | in: 0024, 0025, 0026, 0027, 0028, 0031, 0032, 0033 / out: 0006, 0015, 0022 | supersede-partial | 0033 | The header names only point 1 and the 1024 convention. The `aclida-1` envelope and the `parsingMode`/`x-aclida-topic` encoding are superseded too. |
| 0024 | Renderers as external schema-only tools | accepted | accepted | accepted, partially superseded | in: 0025, 0026, 0027, 0028, 0032, 0035 / out: 0006, 0023 | supersede-partial | 0025, 0028, 0033 | Rule 2 ("MUST NOT import `Aclida.CLI.*`") was overturned for the argv surface by 0028. The `aclida-man` recipe was superseded by 0025 and `aclida-1` by 0033, with no back-links. |
| 0025 | Multi-format doc tool crate | accepted | accepted | accepted, partially superseded | in: 0027, 0028 / out: 0023, 0024 | supersede-partial | 0028 | Rule 3 (no `Aclida.CLI.*` import) was overturned by 0028, and `libs/man` is now `libs/docgen`. The rest holds (one binary, `--format`). |
| 0026 | Completion polish, deferred pivot consumer | accepted | accepted | accepted | in: — / out: 0014, 0023, 0024 | keep+fix | — | Holds. The lineage `.sdoc` reference is written as if live. |
| 0027 | i18n translation seam | accepted | accepted | accepted | in: 0029, 0030 / out: 0003, 0006, 0015, 0023, 0024, 0025 | keep+fix | — | Implemented (`Translate`, `Translation_Request`, `Normalize_Locale`). ADR-0030 extended it (`Tr_Text`, severity msgctxt) with no back-link. Fix the lineage `.sdoc` reference. |
| 0028 | Docgen dogfooding (cli dependency) | accepted (+2 notes) | accepted | accepted | in: 0029, 0030, 0031 / out: 0023, 0024, 0025, 0029 | fold-in | 0029, 0030, 0031 | Amendment text is already in point 5, but ADR-0030's 2026-10-01 amendment is unattributed and 0030/0031 are missing from Links. Normalize to `Amended by:` header lines. |
| 0029 | Option occurrence policy | accepted (amended KI-017) | accepted | accepted, partially superseded | in: 0028, 0030, 0031, 0033 / out: 0004, 0027, 0028 | supersede-partial | 0030, 0031 | The error text format was superseded by 0030. "Optional values out of scope / min 0 rejected by precondition" and "no delimiter declarable" were superseded by 0031. No forward links. |
| 0030 | Diagnostic value and rendering | accepted | accepted | accepted (amended 2026-10-01) | in: 0028 / out: 0015, 0016, 0019, 0027, 0029 | keep+fix | — | Three in-place amendments dated 2026-10-01 are not in the header. It silently amends 0007/0012 (per-level lexing), 0029 (error text) and 0028 point 5. |
| 0031 | Option value surface | accepted | accepted | accepted (amended 2026-10-02) | in: 0028, 0033 / out: 0023, 0028, 0029 | keep+fix | — | Implemented (`Option_Arity`, `Delimiter_Set`, `Hint_Text`, `Word_Capture_Mode`; `Set_List_Delimiter` gone). The header lacks `Amends: 0028, 0029` and the 2026-10-02 ergonomics amendment. |
| 0032 | Command-scoped env vars | accepted | accepted | accepted | in: 0033, 0034 / out: 0015, 0023, 0024 | keep+fix | — | The IR key `x-aclida-inheritable` was replaced by `recursive` (0033 §6); no code emits it. Fix the lineage `.sdoc` reference. |
| 0033 | IR dialect `aclida-2` | accepted | accepted | accepted | in: 0034, 0035 / out: 0023, 0029, 0031, 0032 | fold-in | 0034 | §9 already carries 0034's amendment note. Add header `Supersedes: ADR-0023 (point 1, 1024 arity, aclida-1)`, `Amended by: ADR-0034`, `Extended by: ADR-0035`. |
| 0034 | Command-scoped constraints | accepted (Amends 0033 §9) | accepted | accepted | in: 0035 / out: 0015, 0032, 0033 | keep+fix | — | Correct, and its link to 0033 points both ways. Only the lineage `.sdoc` reference is stale. |
| 0035 | Documentation facts in the IR | accepted (Extends 0033, 0024) | accepted | accepted | in: — / out: 0015, 0024, 0033, 0034 | keep+fix | — | Implemented (`Set_License`, `Add_See_Also`, `x-aclida-builtin-role`). "Extends:" is not a header term elsewhere, and neither 0024 nor 0033 points back. Fix the `.sdoc` reference. |

## Findings

### ADR-0002 — retire → 0007, 0013

1. The decision (`docs/adr/0002-use-applicative-pattern.md:30-34`, "parser can be
   statically analyzed… help generation by traversing the parser structure")
   was never implemented. The parser consumes tokens one by one
   (`libs/cli/src/aclida-cli-parsing-parser.ads:17-23`, "Consume tokens
   sequentially from lexer output"). Commands are built by the
   `Root_Command` builder and typed factories
   (`libs/cli/src/aclida-cli-commands-root_command.ads:149`, `New_Root_Command`).
   Help is built from the registered command model. A search of
   `libs/*/src` for "applicative" finds nothing. **Edit:** replace the body
   with a tombstone ("superseded/never implemented — see ADR-0007 for parsing
   and ADR-0013 for command definition") and set the index status to
   `superseded`.
2. Dependents still cite it as live: `docs/adr/0007-lexer-parser-architecture.md:94`
   ("Depends on: ADR-0002") and `docs/architecture/03-building-blocks.md:175`
   ("Applicative pattern (ADR-0002)"). **Edit:** drop the 0007 dependency in
   pass-2 (arc42 line goes to pass-4).

### ADR-0003 — keep+fix

1. The ADR states Gold as achieved scope ("Proves absence of runtime errors",
   `docs/adr/0003-spark-gold-target.md:35-46`, targets `:57-62`). In fact
   `libs/cli` has about 600 SPARK legality errors and its proof is deferred
   by decision (`docs/known-issues.md:396-413`). `tools/prove.sh:23`: "libs/cli
   does not pass yet". **Edit:** add a "Current state" section. Proof is scoped
   per crate on its own sources (`tools/prove.sh`, KI-039). common, style,
   reflow, layout, aclida_terminal and docgen pass; cli is red pending per-unit
   SPARK ports or explicit SPARK_Mode Off boundaries.
2. arc42 contradicts the ADR's own target-versus-state distinction: it labels
   every layer "SPARK Level: Gold" (`docs/architecture/03-building-blocks.md:171,176,181`;
   `docs/architecture/04-runtime-view.md:59,76,88,99`). **Edit:** none here;
   flag for the pass-4 consistency sweep.
3. The Links point at lineage UIDs only (`:67`, NFR-SPARK-001/002). Fine as
   lineage; **Edit:** add the live HLR file reference.

### ADR-0004 — keep+fix

1. The API sketch (`docs/adr/0004-local-priority-conflict-resolution.md:63-71`,
   `Get_Option (Name) return String_Type`) does not match the code
   (`libs/cli/src/aclida-cli-context.ads:355-390`: `Get_Option (Ctx, Name,
   Strategy) return Option_Result`, `Get_Local_Option (Ctx, Name)`, …). The
   enum matches (`libs/cli/src/aclida-cli-command-options.ads:89-93`), and the
   per-application setter exists
   (`libs/cli/src/aclida-cli-commands-root_command.ads:774`). **Edit:**
   replace the sketch with the real signatures.
2. These are by-name accessors, the very pattern ADR-0015 bans. The code
   documents them as the retained exception
   (`libs/cli/src/aclida-cli-context.ads:46-51`, "LEVEL-AWARE-CAPTURED-OPTIONS
   … will migrate them"). Neither ADR says so. **Edit:** add "Related:
   ADR-0015 (sanctioned by-name exception until LEVEL-AWARE-CAPTURED-OPTIONS)".
3. The incoming link from ADR-0029 (`docs/adr/0029-option-occurrence-policy.md:192-194`,
   "Conflict_Strategy … unchanged") is one-way. **Edit:** add "Related: ADR-0029
   (occurrences of one option ≠ conflicts between same-named options)".

### ADR-0005 — keep+fix

1. The repository tree (`docs/adr/0005-mono-repo-structure.md:55-73`) lists
   `prompts/` and `progress/` (absent) and a root `examples/` (absent; examples
   live in `libs/cli/examples/`). It omits the existing `libs/common`,
   `libs/docgen` and `libs/aclida_terminal` (`ls libs`). **Edit:** redraw the
   tree from `ls libs`.
2. The meta-package sample (`:85-96`) depends on six crates. The real
   manifest depends on `aclida_cli` only, with the others commented "Future"
   (`meta/aclida/alire.toml:13-19`). **Edit:** show the real manifest.

### ADR-0006 — keep+fix (see Q3)

1. The decision (`docs/adr/0006-generic-string-abstraction.md:28`, "Generic
   signature package … users instantiate Aclida with their preferred string
   type", implementation notes `:75-84`) is not the code. The backend is a
   build-time GPR scenario (`libs/cli/aclida_cli.gpr:13-15`,
   `String_Type_Choice` = standard | wide_string | wide_wide_string | uxstring |
   vss | custom, `external ("STRING_TYPE", "standard")`). Units `with` the
   anystrings package directly
   (`libs/common/src/aclida-containers-string_vectors.ads:21`, `with String_Types;
   use String_Types;`). No generic formal string type exists. **Edit:** rewrite
   the Decision Outcome and Implementation Notes around the anystrings crate
   and the `STRING_TYPE` build switch, keeping the "interface, not
   implementation" rationale.
2. Later ADRs cite ADR-0006 as the anystrings decision
   (`docs/adr/0017-pluggable-value-providers-instead-of-bundled-config-parsers.md:34-35`,
   `docs/adr/0018-string-type-for-user-value-getters.md:9`). ADR-0006 never names
   anystrings. **Edit:** name the crate and the backend list.
3. "Standard.String UTF-8 as the default" (`:28`, `:84`) is wrong: the
   default `standard` backend is `Unbounded_String` (AGENTS.md § Backend
   portability). **Edit:** correct the default.

### ADR-0007 — keep+fix

1. `docs/adr/0007-lexer-parser-architecture.md:94` "Depends on: ADR-0002":
   ADR-0002 was never built (see 0002 F1). **Edit:** remove, and reword
   `:16`/`:27` to drop "parser-as-data".
2. ADR-0030 changed the lexer contract without amending this ADR: argv is
   classified per command level and tokens carry argv positions
   (`docs/adr/0030-diagnostic-value-and-rendering.md:196-213`;
   `libs/cli/src/aclida-cli-parsing-lexer.ads:209`, `Tokenize_Args_Leveled`).
   **Edit:** add "Amended by: ADR-0030 (per-level classification, token spans)".

### ADR-0008 — keep+fix

1. "Vaton provides `Scan_Integer`"
   (`docs/adr/0008-vaton-integration.md:79-82`). The code dispatches on
   `Vaton.Number` / `Number_Kind` produced by `Radix_Literals.Parse`
   (`libs/common/src/aclida-conversion.adb:38-45`). **Edit:** describe the
   current call path.
2. The link to ADR-0021 is one-way: 0021 `:132` depends on 0008, and 0008 has
   no forward link. **Edit:** add "Amended by: ADR-0021 (radix_literals
   front-end)".

### ADR-0009 — keep+fix

1. The families are named `Constrained_Integers`, `Constrained_Floats`, …
   (`docs/adr/0009-generic-type-system.md:77-105`). In code they are child
   packages `Aclida.CLI.Types.Constrained.{Integers,Floats,Fixed_Point,Enumerations,Modular}`.
   Two more families, `Booleans` and `Strings`, exist and are not listed
   (`libs/cli/src/aclida-cli-types-constrained-booleans.ads:74`,
   `libs/cli/src/aclida-cli-types-constrained-strings.ads:90`). **Edit:**
   rename and add both families.

### ADR-0010 — keep+fix

1. The "Result Type Design" sketch (`docs/adr/0010-functional-result-types.md:80-101`)
   declares its own discriminated record. The code instantiates the
   `functional` crate and re-exports it
   (`libs/common/src/aclida-results.ads:25,38,46`, `subtype Result is
   Impl.Result`), with primary names `Success`/`Failure`/`Is_Success`
   (`:53-71`). **Edit:** replace the sketch and name the `functional` crate.

### ADR-0011 — keep+fix

1. The hierarchy (`docs/adr/0011-polymorphic-argument-hierarchy.md:47-52`)
   lacks `Environment_Variable is abstract new Abstract_Argument`
   (`libs/cli/src/aclida-cli-arguments.ads:1169`). **Edit:** add it.
2. `type Argument_Access is access all Abstract_Argument'Class` (`:90`) is now
   `Nullable_Argument_Access` plus `subtype Argument_Access is not null …`
   (`libs/cli/src/aclida-cli-arguments.ads:151,156`). **Edit:** update the
   snippet.

### ADR-0012 — keep+fix

1. "Two tokenization modes" (`docs/adr/0012-posix-short-option-compliance.md:39-40,70-84`):
   ADR-0030 added a third, per-level mode
   (`libs/cli/src/aclida-cli-parsing-lexer.ads:209`, `Tokenize_Args_Leveled`;
   `docs/adr/0030-diagnostic-value-and-rendering.md:196-213`). **Edit:** add
   the mode and "Amended by: ADR-0030".

### ADR-0013 — keep+fix

1. The "Built-in Subcommands" list (`docs/adr/0013-root-command-entry-point.md:56-62`)
   names `help` and `version` only. Run also registers `completion`,
   `__complete` (ADR-0014), `__dump-registry` (ADR-0023) and `shortcut`
   (`libs/cli/src/aclida-cli-commands-root_command.ads:2017-2022`). **Edit:**
   list them with their ADRs.
2. The signature list shows one `Run` (`:73`). The code has argv and sink
   overloads (`libs/cli/src/aclida-cli-commands-root_command.ads:1561,1578,1600-1604`).
   **Edit:** mention the overloads.

### ADR-0014 — keep+fix

1. Status `proposed` (`docs/adr/0014-shell-completion-architecture.md:3`;
   index `docs/adr/README.md:45`), yet the design is shipped: the
   `completion` and hidden `__complete` subcommands exist
   (`libs/cli/src/aclida-cli-commands-root_command.ads:1804-1810`), and
   ADR-0026 polishes this engine. **Edit:** `accepted` in the header and the
   index.
2. The protocol section (`:120-124`, `--words` / `--cursor`) contradicts the
   flow at `:73` and the code
   (`libs/cli/src/aclida-cli-completion-shells-bash_backend.adb:36`,
   `__complete -- "${COMP_WORDS[@]:1}"`; no `--words` in `libs/cli/src`).
   **Edit:** describe the `__complete -- <words…>` protocol.
3. The provider snippet (`:105-114`) uses dot-chained builder syntax that
   does not exist. The API is `Set_Completion_Provider` / `Set_Value_Hint`
   (`libs/cli/src/aclida-cli-arguments.ads:559,572`). **Edit:** replace
   the snippet.
4. The relation with ADR-0026 is one-way. **Edit:** add "Refined by:
   ADR-0026".

### ADR-0015 — keep+fix (see Q2)

1. Status `proposed` (`docs/adr/0015-ban-name-and-index-lookups-in-handlers.md:3`;
   `docs/adr/README.md:46`). The narrowing it defers to
   (`:39`, EXECUTION-CONTEXT-NARROW) has landed: there is no `Get_Argument` /
   `Get_Flag` (name) / index accessor among the public subprograms of
   `libs/cli/src/aclida-cli-context.ads:241-492`, and the package header says
   values live on captured handles (`:22-44`). Tech spec:
   `docs/tech-specs/execution-context-narrow.md`. **Edit:** `accepted`. Rewrite
   `:11`, `:34`, `:36-42`, `:58` (transition and legacy surface) as done.
2. One by-name surface remains on purpose: the FUNC-PARSE-005 level-aware
   accessors (`libs/cli/src/aclida-cli-context.ads:355-390`), justified in
   `:46-51`. **Edit:** record it as a scoped exception that links ADR-0004
   and the future LEVEL-AWARE-CAPTURED-OPTIONS.
3. arc42 still shows the banned style: `docs/architecture/04-runtime-view.md:356-360`
   (`context.Get_Argument("repo")`) and
   `docs/architecture/03-building-blocks.md:323-327` (`Get_Argument_Ref (Ctx,
   Name)`). **Edit:** none here; pass-4.

### ADR-0017 — keep+fix

1. `docs/adr/0017-pluggable-value-providers-instead-of-bundled-config-parsers.md:104-105`
   points at `docs/requirements/02-functional/cli/shell.sdoc` as the
   requirement source. **Edit:** label it lineage and add the live
   `requirements/` file.

### ADR-0018 — keep+fix

1. The getter table (`docs/adr/0018-string-type-for-user-value-getters.md:79`)
   lists `Aclida.CLI.Context.Get_Argument` and `Get_Raw_Argument`. Neither
   exists any more (`libs/cli/src/aclida-cli-context.ads:241-492`; removed by
   the ADR-0015 narrowing). **Edit:** annotate them as since removed.
2. The T3 follow-up (`:37-39`, `:85-86`, `XXX(t3)` markers): a search of
   `libs/*/src` finds no `XXX(t3)`. **Edit:** mark the follow-up as closed.
3. "four supported backends" (`:9-10`, `:21`). The build accepts six
   choices including `vss` (`libs/cli/aclida_cli.gpr:13-14`), and KI-039
   reports suites on five backends (`docs/known-issues.md:381`). **Edit:**
   align the backend list (also in 0019 `:24`).

### ADR-0019 — keep+fix

1. Header status `implemented (commits …)`
   (`docs/adr/0019-terminal-output-abstraction.md:3`; index
   `docs/adr/README.md:50`) is not in the vocabulary. **Edit:** `accepted`,
   keep the implementation dates in a note.
2. The body still says "Implementation is deferred to track T8 … raises
   `Program_Error`" (`:20`, `:57`, `:208`). `libs/aclida_terminal/src/aclida-terminal.adb`
   is a real body. **Edit:** rewrite those passages in the past tense or drop
   them.
3. "delete `Aclida.Style.Render`" (`:31`, `:174`, `:190`, `:234`, `:264`).
   `Render` still exists and gained overloads in KI-039
   (`libs/style/src/aclida-style.ads:543,609`; `docs/known-issues.md:366-372`).
   **Edit:** state that `Render` survives, and why, or keep the deletion as an
   open follow-up.
4. "`Ada.Text_IO` forbidden anywhere in the workspace" (`:192`, `:239`; enforced
   by `scripts/check-no-ada-text-io.sh` over `libs/*/src`). Live
   non-comment uses exist: `libs/cli/src/aclida-cli-types-constrained-floats.adb:16,37`
   and `libs/cli/src/aclida-cli-types-constrained-fixed_point.adb:16,96`
   (`Ada.Text_IO.Float_IO`), and `libs/docgen/src/aclida_docgen-writer.adb:15,35-42`.
   **Edit:** record the actual rule and its exceptions (Float_IO image, docgen
   file I/O), or flag the drift (see Q7).
5. Stale follow-ups. The legacy `libs/cli/src/aclida-style.ads` duplicate
   (`:253`) no longer exists (no such file in `libs/cli/src`).
   `Command.Get_Description` / `Get_Long_Description` "still return
   `Standard.String`" (`:304`), but they now return `String_Type`
   (`libs/cli/src/aclida-cli-command.ads:306,310`). The "wide-backend status"
   paragraph (`:300`) is superseded by the five-backend runs
   (`docs/known-issues.md:381`). **Edit:** close these items.

### ADR-0020 — keep+fix

1. Point 10 (`docs/adr/0020-provider-pattern-conventions.md:200-210`) shows
   `type My_Provider is new Value_Provider and Shortcut_Provider with private;`.
   Both parents are `abstract tagged limited` types, not interfaces
   (`libs/cli/src/aclida-cli-value_providers.ads:276`,
   `libs/cli/src/aclida-cli-shortcuts.ads:127`), so this is illegal Ada. It also
   contradicts the ADR's own driver (`:52-56`). **Edit:** fix the example
   (for instance, compose by containment) or make the convention require
   interfaces.
2. Line references into `root_command.ads` are stale: `:155` cites `:289,304`
   for `Register_Value_Provider`, now
   `libs/cli/src/aclida-cli-commands-root_command.ads:333,348`; `:174` cites
   `:1145` for `Env_Entity_Handle`, now `:1953`. **Edit:** cite by name, not
   by line.
3. `:309-313` point at `docs/requirements/02-functional/cli/shell.sdoc` as
   live. **Edit:** label it lineage.

### ADR-0021 — keep+fix

1. "Ancillary crates (`aclida_terminal`, `aclida_cli`, `aclida_layout`,
   `aclida_reflow`, `aclida_style`) that were pinning `vaton` … have been
   pruned" (`docs/adr/0021-radix-literals-front-end.md:122-127`). Every one of
   them still declares `vaton` and `radix_literals`: `libs/cli/alire.toml:45-46`,
   `libs/style/alire.toml:16-17`, `libs/reflow/alire.toml:16-17`,
   `libs/layout/alire.toml:16-17`, `libs/aclida_terminal/alire.toml:15-16`. Only
   `libs/common/src/aclida-conversion.adb:11-12` `with`s them. **Edit:** correct
   the paragraph, or open a cleanup task (see Q8).
2. The design-motivation link (`:131`) targets
   `existing/prompts/aclida-next/T4-numeric-adapter.md`, in the git-ignored
   `existing/` area; it is absent from this worktree. **Edit:** label it as a
   local-only reference, or link the radix_literals README.
3. The "filesystem pin" note (`:71-74`) says the pin follows the anystrings
   convention. Still true (`libs/common/alire.toml:25`). Keep.

### ADR-0022 — keep+fix

1. `docs/adr/0022-explicit-topic-declaration-vs-handler-inference.md:135`
   points at `docs/requirements/02-functional/cli/help-topics.sdoc` as what it
   implements. **Edit:** label it lineage.
2. `:139` "ADR-0015 (band on name/index lookups" is a typo. **Edit:** "ban".

### ADR-0023 — supersede-partial → 0033

1. The header (`docs/adr/0023-pivot-first-command-ir-export.md:3-4`) names
   only "point 1 field-name list and the 1024 arity convention". The envelope
   `"schema": "aclida-1"` (`:73`) is superseded too: the producer emits
   `aclida-2` (`libs/cli/src/aclida-cli-command-serialization.ads:201`), and
   docgen rejects `aclida-1`
   (`libs/docgen/src/aclida_docgen-json_reader.adb:2648-2653`). **Edit:**
   extend the header list.
2. "topics surface as `parsingMode: "topic"` + `x-aclida-topic: true`" (`:117-118`)
   is superseded by 0033 §3 (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:103`).
   The code emits `x-aclida-parsing-mode`
   (`libs/cli/src/aclida-cli-command-serialization.adb:1612`), and
   `x-aclida-topic` is absent from `libs/cli/src`. **Edit:** strike or annotate
   the line.
3. Index status (`docs/adr/README.md:54`) reads plain `accepted`. **Edit:**
   "accepted, partially superseded by 0033".

### ADR-0024 — supersede-partial → 0025, 0028, 0033

1. Rule 2 "MUST NOT import `Aclida.CLI.*`"
   (`docs/adr/0024-renderers-as-external-schema-only-tools.md:88-95`) was
   overturned for the argv surface by ADR-0028. The docgen command-line units
   `with Aclida.CLI.*` (`libs/docgen/src/aclida_docgen-command.ads:43-46`,
   `libs/docgen/src/aclida_docgen-options.adb:46-49`). 0024 has no back-link.
   **Edit:** add "Partially superseded by ADR-0028 (rule 2: argv surface)" in
   the header and annotate rule 2.
2. The recipe `myapp __dump-registry | aclida-man > myapp.1` (`:85`) uses the
   binary name superseded by ADR-0025 (binary is `aclida-doc`,
   `libs/docgen/aclida_docgen.gpr:20`). **Edit:** annotate the recipe and add
   "Refined by: ADR-0025".
3. `"schema": "aclida-1"` (`:11`, `:90`) was superseded by ADR-0033
   (`libs/cli/src/aclida-cli-command-serialization.ads:201`). **Edit:**
   annotate.
4. ADR-0035 declares "Extends: … ADR-0024"
   (`docs/adr/0035-documentation-facts-in-the-ir.md:6`). That link is
   one-way. **Edit:** add "Extended by: ADR-0035".

### ADR-0025 — supersede-partial → 0028

1. Rule 3 "No `Aclida.CLI.*` import"
   (`docs/adr/0025-multi-format-doc-tool-crate.md:72-74`, also `:40-42`) was
   overturned by ADR-0028 (same evidence as 0024 F1). **Edit:** header
   "Partially superseded by ADR-0028 (rule 3)" and annotate the rule.
2. "The crate currently at `libs/man`" (`:60-61`). The crate is `libs/docgen`
   with binary `aclida-doc` (`libs/docgen/aclida_docgen.gpr:20`). **Edit:**
   record the resolved name.
3. `:112` points at `docs/requirements/markdown-docs.sdoc` as live. **Edit:**
   label it lineage.

### ADR-0026 — keep+fix

1. `docs/adr/0026-completion-polish-pivot-direction.md:121` says it implements
   `docs/requirements/02-functional/cli/shell.sdoc`. **Edit:** label it
   lineage. (Its context paragraph `:21-27` quotes `aclida-1` and the 0024
   rule as they stood on 2026-09-26; this is historical context and can stay.)

### ADR-0027 — keep+fix

1. `docs/adr/0027-i18n-framework-agnostic-translation-seam.md:194-195`
   implements `docs/requirements/02-functional/cli/i18n.sdoc`. **Edit:** label
   it lineage.
2. ADR-0030 extended the seam (`Call_Sites.Tr_Text`, severity and label
   msgctxt; `docs/adr/0030-diagnostic-value-and-rendering.md:43-45,83-85,167-170`;
   `libs/cli/src/aclida-cli-i18n-call_sites.ads` declares `Tr_Text`). 0027 has
   no back-link. **Edit:** add "Extended by: ADR-0030".
3. The negative consequence "duplicate suggestion phrasing in `Aclida.CLI.Errors`
   and `Root_Command.Format_Suggestions` must be unified" (`:146-148`):
   `Format_Suggestions` is now declared only in
   `libs/cli/src/aclida-cli-errors.ads`. **Edit:** mark it resolved.

### ADR-0028 — fold-in ← 0029, 0030, 0031

1. Point 5 holds an amendment dated 2026-10-01
   (`docs/adr/0028-docgen-dogfooding-cli-dependency.md:107-120`) that the
   header does not attribute. It is ADR-0030's (`docs/adr/0030-diagnostic-value-and-rendering.md:124-126`,
   "aclida-doc, ADR-0028 point 5 amended"). **Edit:** add a header line
   "Amended by: ADR-0030 (2026-10-01, point 5)".
2. The header "Note" lines (`:6-14`) cover 0029 and 0031, but Links (`:178-193`)
   list 0029 only. **Edit:** convert the notes to `Amended by:` lines and add
   0030 and 0031 to Links.
3. 0028 amends ADR-0024 rule 2 (`:18-25`, `:180-181`) and ADR-0025 rule 3, but
   its header does not say `Amends:`. **Edit:** add "Amends: ADR-0024 (rule 2),
   ADR-0025 (rule 3)".
4. `:192-193` point at `docs/requirements/man-pages.sdoc` and
   `markdown-docs.sdoc` as live. **Edit:** label them lineage.

### ADR-0029 — supersede-partial → 0030, 0031

1. Message format: §2 prescribes `Error: Option '{0}' cannot be used more than
   once.` (`docs/adr/0029-option-occurrence-policy.md:160-172`). ADR-0030
   changed the frame (`docs/adr/0030-diagnostic-value-and-rendering.md:96`),
   and the code uses msgid `option {0} cannot be used more than once`
   (`libs/cli/src/aclida-cli-commands-root_command.adb:4971`). **Edit:**
   annotate §2 "message wording superseded by ADR-0030".
2. Optional values and the minimum of 0: §1 says a minimum-0 arity "fails its
   factory precondition" and that optional values are "out of scope"
   (`:124-128`). ADR-0031 replaced both with the `Option_Arity` type
   (`libs/cli/src/aclida-cli-arity.ads:225`) and `Create_Optional_Value_Option`
   (`libs/cli/src/aclida-cli-arguments.ads:999`). **Edit:** annotate as
   superseded by 0031 §1–2.
3. Delimiters: "No option can declare a delimiter at run time yet" (`:135-139`)
   is superseded by 0031 §3 (`Delimiter_Set`,
   `libs/cli/src/aclida-cli-arguments.ads:296`). **Edit:** annotate.
4. Type shape: `type Occurrence_Policy is (Single, Repeatable, Last_Wins)`
   (`:152`). The code has `Occurrence_Declaration` with `Root_Default` and
   `subtype Occurrence_Policy … range Single .. Last_Wins`
   (`libs/cli/src/aclida-cli-occurrences.ads:65-76`). **Edit:** update the
   snippet.
5. There are no forward links to 0030 or 0031. Both cite 0029, so the
   relation is one-way. **Edit:** add "Partially superseded by: ADR-0030 (error
   text), ADR-0031 (optional values, delimiters, option arity type)" to the
   header.

### ADR-0030 — keep+fix

1. Three in-place amendments dated 2026-10-01 (`docs/adr/0030-diagnostic-value-and-rendering.md:109`,
   `:120`, `:155`) are not in the header (`:3`). **Edit:** "accepted (amended
   2026-10-01: highlights, names and values, condition-first constraint text)".
2. It silently amends ADR-0007/0012 (per-level classification `:196-213`;
   `libs/cli/src/aclida-cli-parsing-lexer.ads:209`), ADR-0029 (error wording,
   see 0029 F1) and ADR-0028 point 5 (`:124-126`). **Edit:** add an "Amends:"
   header line.

### ADR-0031 — keep+fix

1. The "Ergonomics (2026-10-02)" follow-up (`docs/adr/0031-option-arity-surface.md:403-429`)
   is an in-place amendment that the header (`:3-5`) does not mention.
   **Edit:** "accepted (amended 2026-10-02: ergonomics)".
2. It amends ADR-0028 (`:508`, Links only) and supersedes parts of ADR-0029
   (`:9-20`, `:506` "Builds on") without saying so in the header. **Edit:** add
   "Amends: ADR-0028 (point 5); Supersedes in part: ADR-0029 §1 (optional
   values, delimiters)".
3. Implementation matches: `Option_Arity` (`libs/cli/src/aclida-cli-arity.ads:225`),
   `Word_Capture_Mode` (`:258`), `Hint_Text`/`Delimiter_Set`
   (`libs/cli/src/aclida-cli-arguments.ads:269,296`). `Set_List_Delimiter`
   is absent from `libs/cli/src`. No edit is needed for these.

### ADR-0032 — keep+fix

1. IR: entities carry `"x-aclida-inheritable": false` when not inheritable
   (`docs/adr/0032-command-scoped-environment-variables.md:101-104`). ADR-0033
   §6 replaced this with `recursive`
   (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:163-166`), and
   `x-aclida-inheritable` does not occur in `libs/cli/src` or `libs/docgen/src`.
   **Edit:** annotate as superseded by 0033 §6 and add the back-link.
2. `:150` points at `docs/requirements/02-functional/cli/env.sdoc` as live.
   **Edit:** label it lineage.

### ADR-0033 — fold-in ← 0034

1. The relation to ADR-0023 sits only in "Related" (`docs/adr/0033-ir-dialect-alignment-aclida-2.md:305`).
   The header (`:3-5`) has no `Supersedes:` line, unlike 0034's `Amends:`.
   **Edit:** add "Supersedes: ADR-0023 (point 1, 1024 arity, `aclida-1` envelope,
   topic encoding)".
2. The 0034 amendment is already folded at `:197-200` and `:224-225`.
   **Edit:** add "Amended by: ADR-0034 (§9)" to the header.
3. ADR-0035 extends this dialect (`docs/adr/0035-documentation-facts-in-the-ir.md:6,109-119`;
   `libs/cli/src/aclida-cli-command-serialization.adb:1623`). **Edit:** add
   "Extended by: ADR-0035".

### ADR-0034 — keep+fix

1. `docs/adr/0034-command-scoped-constraints.md:167` points at
   `docs/requirements/02-functional/cli/val.sdoc` as live. **Edit:** label it
   lineage. (The `Amends: ADR-0033 §9` link points both ways; the code matches:
   `libs/cli/src/aclida-cli-commands-root_command.ads:876,907`.)

### ADR-0035 — keep+fix

1. `docs/adr/0035-documentation-facts-in-the-ir.md:6` "Extends:" is a header
   term no other ADR uses, and neither ADR-0024 nor ADR-0033 points back.
   **Edit:** keep it as `Extends:` but add the reciprocal "Extended by:" in
   0024 and 0033 (or use `Amends:`; see Q9).
2. `:149` points at `docs/requirements/02-functional/cli/doc-facts.sdoc` as live.
   **Edit:** label it lineage.

### Index (`docs/adr/README.md`) — pass-2 follow-up, not an ADR row

- `:45` 0014 `proposed` → `accepted`; `:46` 0015 `proposed` → `accepted`;
  `:50` 0019 `implemented` → `accepted`; `:54` 0023 → "accepted, partially
  superseded"; 0002 → `superseded`; 0024/0025/0029 → "accepted, partially
  superseded".
- `docs/AGENTS.md` says "13 Architecture Decision Records" and its key-ADR
  table stops at 0011. Stale; for pass-4.

## Link graph

Explicit links are as declared in an ADR. "implicit" means a later ADR
changes the rule without saying so in the target. "(one-way)" marks a link
whose target does not point back.

- ADR-0007 --depends-on--> ADR-0002 (whole; target never implemented) (one-way)
- ADR-0008 --depends-on--> ADR-0003 (one-way)
- ADR-0008 --complemented-by--> ADR-0010 (two-way, 0010 `:123`)
- ADR-0009 --depends-on--> ADR-0008 (one-way)
- ADR-0009 --complemented-by--> ADR-0006 (one-way)
- ADR-0010 --depends-on--> ADR-0003 (one-way)
- ADR-0011 --depends-on--> ADR-0009 (one-way)
- ADR-0012 --depends-on--> ADR-0007 (one-way)
- ADR-0013 --depends-on--> ADR-0007, ADR-0011 (one-way)
- ADR-0014 --related--> ADR-0007, ADR-0011, ADR-0013 (one-way)
- ADR-0015 --depends-on--> ADR-0003, ADR-0011 (one-way)
- ADR-0016 --depends-on--> ADR-0003; --related--> ADR-0010 (one-way)
- ADR-0017 --references--> ADR-0006, ADR-0010 (one-way)
- ADR-0018 --informed-by--> ADR-0006 (one-way)
- ADR-0019 --depends-on--> ADR-0003, ADR-0006, ADR-0016; --related--> ADR-0014, ADR-0018 (one-way)
- ADR-0020 --references--> ADR-0006, ADR-0010, ADR-0011, ADR-0015, ADR-0017 (one-way)
- ADR-0021 --amends(implicit)--> ADR-0008 (Integration Details: Scan_Integer → Radix_Literals front-end) (one-way)
- ADR-0021 --depends-on--> ADR-0003 (one-way)
- ADR-0022 --related--> ADR-0011, ADR-0013, ADR-0015 (one-way)
- ADR-0023 --related--> ADR-0006, ADR-0015, ADR-0022 (one-way)
- ADR-0024 --builds-on--> ADR-0023 (one-way)
- ADR-0025 --amends--> ADR-0024 (packaging; `aclida-man` binary name superseded) (one-way)
- ADR-0026 --related--> ADR-0014, ADR-0023, ADR-0024 (one-way)
- ADR-0027 --related--> ADR-0003, ADR-0006, ADR-0015, ADR-0023, ADR-0024, ADR-0025 (one-way)
- ADR-0028 --amends--> ADR-0024 (rule 2, schema-only/no `Aclida.CLI.*` import) (one-way)
- ADR-0028 --amends(implicit)--> ADR-0025 (rule 3) (one-way; 0028 cites 0025 only as "preserved")
- ADR-0029 --amends--> ADR-0028 (point 5) (two-way: 0028 header note)
- ADR-0029 --related--> ADR-0004, ADR-0027 (one-way)
- ADR-0029 --self-amended--> ADR-0029 (§2 Last_Wins, KI-017, 2026-09-29)
- ADR-0030 --amends(implicit)--> ADR-0028 (point 5, 2026-10-01 amendment, unattributed in 0028)
- ADR-0030 --supersedes(implicit)--> ADR-0029 (§2 error-message wording) (one-way)
- ADR-0030 --amends(implicit)--> ADR-0007 (per-level classification, token spans) (one-way)
- ADR-0030 --amends(implicit)--> ADR-0012 (third tokenization mode) (one-way)
- ADR-0030 --extends(implicit)--> ADR-0027 (Tr_Text, severity/label msgctxt) (one-way)
- ADR-0030 --related--> ADR-0015, ADR-0016, ADR-0019 (one-way)
- ADR-0030 --self-amended--> ADR-0030 (highlights, names/values, condition-first text; 2026-10-01)
- ADR-0031 --amends--> ADR-0028 (point 5, KI-012) (two-way: 0028 header note)
- ADR-0031 --supersedes(implicit)--> ADR-0029 (§1 optional values out of scope / min-0 precondition; delimiter not declarable) (one-way)
- ADR-0031 --related--> ADR-0023 (pivot keys) (one-way)
- ADR-0031 --self-amended--> ADR-0031 (Ergonomics, 2026-10-02)
- ADR-0032 --related--> ADR-0015, ADR-0023, ADR-0024 (one-way)
- ADR-0033 --supersedes--> ADR-0023 (point 1, 1024 arity) (two-way: 0023 header)
- ADR-0033 --supersedes(implicit)--> ADR-0023 (`aclida-1` envelope; `parsingMode`/`x-aclida-topic` topic encoding) (0023 header does not list these)
- ADR-0033 --supersedes(implicit)--> ADR-0024 (`aclida-1` marker in rule 2 and context) (one-way)
- ADR-0033 --supersedes(implicit)--> ADR-0032 (`x-aclida-inheritable` → `recursive`) (one-way)
- ADR-0033 --related--> ADR-0029, ADR-0031 (one-way)
- ADR-0034 --amends--> ADR-0033 (§9) (two-way: 0033 `:197`)
- ADR-0034 --related--> ADR-0015, ADR-0032 (one-way)
- ADR-0035 --extends--> ADR-0033 (one-way)
- ADR-0035 --extends--> ADR-0024 (one-way)
- ADR-0035 --related--> ADR-0015, ADR-0034 (one-way)
- ADR-0004 --tension(implicit)--> ADR-0015 (level-aware by-name accessors are the sanctioned exception; neither ADR states it)

## Open questions for the human

- **Q1 (ADR-0002).** Retire ADR-0002 as a tombstone ("never implemented —
  see ADR-0007/0013")? **yes** / **no — keep it as `deprecated` with a
  rationale paragraph instead**.
- **Q2 (ADR-0015).** Promote ADR-0015 to `accepted`, with the level-aware
  `Get_Option`/`Get_Local_Option`/… accessors recorded as the one sanctioned
  by-name exception until LEVEL-AWARE-CAPTURED-OPTIONS? **yes** / **no — keep
  `proposed` until those accessors are migrated too**.
- **Q3 (ADR-0006).** The built design (anystrings, backend chosen at build time)
  is a different decision from the recorded one (generic signature package).
  Pick one: **(a)** rewrite ADR-0006's outcome in place (pre-release, no
  history obligation); **(b)** write a new ADR that supersedes ADR-0006 and
  retire it.
- **Q4 (ADR-0003).** Is SPARK **Gold** still the target for `libs/cli`, or
  is it now **Silver/AoRTE**, with Gold only for selected units (e.g. the
  lexer)? Pick one: **Gold (add a status note only)** / **Silver/AoRTE (amend
  the decision)**.
- **Q5 (0024/0025).** ADR-0025 says it "refines packaging, not the seam" of
  ADR-0024. Merge 0025 into 0024 (one ADR for "external doc tool: placement +
  packaging") or keep both with cross-links? **merge** / **keep both** (this
  inventory assumes keep both).
- **Q6 (0008/0021).** Merge ADR-0021 (radix_literals front-end) into ADR-0008
  (vaton), or keep it separate because each dependency needs its own ADR
  (AGENTS.md anti-pattern "no dependency without ADR justification")?
  **merge** / **keep both** (this inventory assumes keep both).
- **Q7 (ADR-0019).** Live `Ada.Text_IO` uses remain (`Float_IO` in
  `aclida-cli-types-constrained-{floats,fixed_point}.adb`, docgen
  `aclida_docgen-writer.adb`). Do they make `scripts/check-no-ada-text-io.sh`
  fail today? This pass did not run it. Should ADR-0019 **record
  exceptions** or **keep the strict ban**, with the code to be fixed?
- **Q8 (ADR-0021).** The satellite crates (`style`, `reflow`, `layout`,
  `aclida_terminal`, `cli`) declare `vaton`/`radix_literals` without `with`ing
  them. Should pass-2 **correct the ADR text only**, or should a separate
  code task **prune the manifests** so the ADR becomes true?
- **Q9 (header vocabulary).** Adopt one link vocabulary for pass-2 headers:
  `Supersedes:` / `Superseded by:` / `Amends:` / `Amended by:` /
  `Extends:` / `Extended by:`? Also add "partially superseded" to the index
  status vocabulary (`docs/adr/README.md` lists only proposed / accepted /
  deprecated / superseded)? **yes** / **no — map Extends to Amends**.
