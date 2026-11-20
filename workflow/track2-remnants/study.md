# Track 2 remnants and Run re-entrancy (A15): study

Status: study only, no code changed. Basis: commit `70060293` (branch `track2/remnants-study`, off `main`; T3-11 is merged into `main` at this commit, so T3-11 is not an open dependency).
Decision owner: the human. Each item lists its evidence. Items the study did not verify are listed in section 7.

Citation key: `libs/cli/...` paths are in this worktree. `existing/...` paths are in the main checkout `/home/heziode/workspaces/aclida-next/existing/` (the directory is gitignored and absent from the worktree; read-only use).

## 0. Summary

1. A15 is decided (option B): a nested `Run` is rejected. The rejection is implemented and tested: the gate is at `libs/cli/src/aclida-cli-commands-root_command.adb:8761`, before `Recording.Start_Run` at `:7136`.
2. Full `Run` re-entrancy (per-run argument storage) stays post-release. The handler handle model (ADR-0015, ADR-0043) must be recorded in an ADR before 0.1.0, because it decides the shape of that change.
3. KI-047 limit 2 ("nested runs reset the outer recording state") is stale: the gate runs before the reset, so a nested run cannot reach it. Limit 1 (saturation ties) stays open and accepted. The KI text needs correcting before 0.1.0.
4. Most Track 2 Final-gate items already show as closed in code or requirements: FG-1, FG-3, FG-5, FG-6, FG-7, and the code side of FG-9. Still open: FG-2 (dead code), FG-4 (weak tests), FG-8 (first CI run, human), private `Command.Exit_Codes`, private `Parse_Tree`, string-pipeline visibility and merge, and A15.
5. Verified real callers: `Command.Exit_Codes` has zero field references outside its package. `Parse_Tree` has 53 declaration and use lines in `libs/cli/src` and 25 test lines. The five string-pipeline entry points have no production caller; they are called from about 200 test lines.
6. Recommended pre-0.1.0 public-surface decisions: privatise `Command.Exit_Codes` (zero in-repo breakage); privatise the five string-pipeline entry points behind a test seam (M); keep `Parse_Tree` public for 0.1.0 and document it read-only (privatising it is L).
7. Recommended pre-0.1.0 truth fixes (S): correct KI-047 limit 2, `docs/tech-specs/middleware-chain.md:58`, the stale comment at `root_command.adb:177-178`, and the closure marks in `plan.md`.
8. Optional defensive cleanup (not a release requirement): move `Run_In_Progress := True` inside the protected block. No raising path was found (section 2.9).
9. KI-048 (coverage ratchet red on main, accepted as debt on 2026-11-15) is a release decision in its own right (question Q7).
10. Human-only gates: FG-8 (first GitHub CI run), FG-9 re-pointing of shared Paseo sibling links (outside the repo), and the W5 documentation questions Q1-Q10 (not re-verified here).

## 1. Inventory

Status legend: OPEN (code shows it not done), DONE (code or requirement shows it done), STALE (docs contradict code), PARTIAL.

| # | Item | Origin | State in code (file:line) | Status |
|---|---|---|---|---|
| 1 | Full `Run` re-entrancy (per-run argument storage) | A15 (RRD3-F1, `workflow/track2-review-campaign/questions.md:510-545`); `TRACK2-FINAL-report.md:94-99`; `HANDOFF.md:68-69` | Parsed values live in declarations: `Reset_Run_State` clears `Root_Cmd.Custom_Args` and env entities, `root_command.adb:6416-6437`. Process-wide state: section 3.1. | OPEN, post-release by decision |
| 1a | Nested `Run` rejection | A15 option B, A17 (`questions.md:560-567`; `W2-RD-report.md:766`) | Gate function `root_command.adb:646-653`; rejection line `:635-639`; flag set `:8764`, cleared `:8959` and `:8964`; every public overload gates first: `:8977`, `:9004`, `:9024`. Tests: `libs/cli/tests/src/aclida_captured_run_tests.adb:3075-3190` (handler, hook, middleware); `aclida_middleware_outcome_tests.ads:126`. ADR-0013 `:115-139`. | DONE |
| 1b | KI-047 limit 2 (nested runs reset recording state) | `docs/known-issues.md:1074-1078` | Unreachable. `Run_Core` is called only from `Run_With_Argv` (`:8788`); `Run_With_Argv` only from the three public overloads (`:8987`, `:9007`, `:9035`), each after the gate. `Recording.Start_Run` is called only at `:7136`, inside `Run_Core`. | STALE (section 3.6) |
| 1c | KI-047 limit 1 (saturation ties) | `docs/known-issues.md:1067-1072` | The recording counter saturates (`libs/cli/src/aclida-cli-recording.adb`, `Take_Sequence`). | OPEN, accepted (human 2026-11-14) |
| 2 | Private `Command` (`Exit_Codes` component, RR02-F2, P2) | `questions.md:114-121`, `:134-136`; `plan.md:22-23` | `Exit_Codes : Exit_Code_Vector` is a public component of the public record `Command`: `libs/cli/src/aclida-cli-command.ads:226`. Zero references outside the package (section 2.3). | OPEN, decision Q2 |
| 3 | Private `Parse_Tree` (N4-W1) | `HANDOFF.md:68-69`; `plan.md:22-23`; `questions.md:119` | Public type `libs/cli/src/aclida-cli-parsing-ast.ads:393`; public component `Parse_Result.Tree` `aclida-cli-parsing-parser.ads:109`; public signature `Command.Resolve_Command` `aclida-cli-command.ads:688`. Section 2.4. | OPEN, decision Q3 |
| 4 | String lexer/parser pipeline: visibility and merge (W1 T3) | `W1-triage.md:77`, `:276` (T3 PARTIAL); `questions.md:50-53`; `HANDOFF.md:69` | Public entry points: `Tokenize` `aclida-cli-parsing-lexer.ads:93`, `Tokenize_Args` `:99`, `Tokenize_Args_With_Options` `:163`; `Parse` `aclida-cli-parsing-parser.ads:151`, `Parse_String` `:161`. No production caller (section 2.5). | OPEN, decision Q3 |
| 5 | FG-1 `Get_Option_Value` accessor semantics (N1) | `plan.md:98-100` | Accessor deleted: `ADR-0043` line 158 ("`AST.Get_Option_Value` is deleted (L2)"); no declaration of it in `libs/cli/src`. | DONE (ADR-0043 L2) |
| 6 | FG-2 dead code (N5) | `plan.md:101-102` | `Aclida.Containers.Integer_Vectors` still present: `libs/common/src/aclida-containers-integer_vectors.ads:22`. Its only in-repo users: the package index `libs/common/src/aclida-containers.ads:17` and `libs/common/tests/src/aclida_containers_tests.adb`. Duplicate `String_Vectors` wrappers and two constructors not re-verified. | OPEN, decision Q4 |
| 7 | FG-3 `Tokenize_Args_Leveled` (N6) | `plan.md:103-104` | Pre now stated: `Levels'First = 1 and then Levels'Length = Length (Args)`, `aclida-cli-parsing-lexer.ads:196-200`. Body and tests not re-checked. | DONE (contract stated) |
| 8 | FG-4 weak-test batch (W3) | `plan.md:105-110` | Items still present by name: `Test_Fallback_Help_Flag_Character` `libs/cli/tests/src/aclida_root_command_tests.adb:1036`, `Test_Empty_Epilogue_No_Output` `:1524`, `Test_Set_Per_Command_Mode` `aclida_unknown_parameter_tests.adb:117`. Individual assertions not re-audited. | OPEN, decision Q6 |
| 9 | FG-5 `--help` vs required / repeat validation | `plan.md:111-113` | LLR added: `requirements/llr/llr_8_parse.yaml:1039-1057`, status `implemented`, decision cites FG-5. Test not re-checked. | DONE (requirement) |
| 10 | FG-6 RRA3-F1 (public hook preconditions) | `plan.md:114-116` | Decision recorded: `requirements/llr/llr_3_hooks.yaml:515-520`. Statement and test not re-checked. | DONE (requirement) |
| 11 | FG-7 W-RS3 on `llr_1_cmd.17` | `plan.md:117-118`; `docs/requirements-migration-map.md:886-888` | Split done: `llr_1_cmd.17` carries the chain statement; `llr_1_cmd.20` carries the second-`Next` statement (`requirements/llr/llr_1_cmd.yaml`). | DONE |
| 12 | FG-8 CI never run on a GitHub runner | `plan.md:119-120` | Not a code item. | OPEN, human |
| 13 | FG-9 `checkout-siblings.sh` relinks into the repo parent | `plan.md:121-126` | `NO_LINK=1` opt-out implemented: `tools/ci/checkout-siblings.sh:105`; documented in the header `:28-41`. Re-pointing the shared Paseo links is outside the repo. | DONE in code; human action outstanding |
| 14 | RRD3-F2 (non-exception-safe `Run_State` snapshot and `Restore`) | `questions.md:518-520`; `W2-RD4-packet.md` (context) | No snapshot or restore of `Run_State` in `root_command.adb` (grep). `Run_State` remains as the active run's record, `:180-201`. | DONE (removed by A15 B) |
| 15 | RRD3-F3 (second `Next` after a short-circuit) | `questions.md:521-524` | Replaced by the chain-as-value design (ADR-0042; `llr_1_cmd.17`, `.20`; `docs/plans/studies/s1-middleware-next-2026-11.md:255`). Outer-A / inner-B test not re-checked. | DONE by redesign |
| 16 | Stale comment on the run-state record | `root_command.adb:177-178` | Says a nested `Run` can "save the outer run's state and restore it on every exit (RRD2-F1)". Not true any more. | OPEN (doc) |
| 17 | `Run_In_Progress` set before the protected block | `root_command.adb:8761-8771` | See section 2.9. No raising path found. | OPTIONAL defensive cleanup |
| 18 | `middleware-chain.md` wording | `docs/tech-specs/middleware-chain.md:58` | "A nested run (a run started from a middleware) creates its own chain." Contradicts A15. The tested behaviour is nested `Execute_Command` (`s1-middleware-next-2026-11.md:255`). | OPEN (doc, STALE) |
| 19 | KI-048 coverage ratchet red on main (stale baseline) | `docs/known-issues.md:1084-1109` | Open, accepted as debt before 0.1.0 (human, 2026-11-15, T3-8 lot L3). Symptom: 15 files over baseline; largest `root_command.adb` 430 to 472. Not re-run here. | OPEN, decision Q7 |
| 20 | W5 documentation questions Q1-Q10 | `TRACK2-FINAL-report.md:72-92` | Not re-verified. | OPEN per report |
| 21 | KI-041 (redaction over-masks the tail after a parse error) | `TRACK2-FINAL-report.md:68-70` | Accepted for safety; not in the Track 2 queue. | ACCEPTED (out of scope) |
| 22 | KI-039 SPARK flow errors in `libs/cli` (300 unique) | `TRACK2-FINAL-report.md:69` | Track 3. Dependency for any SPARK claim. | OPEN, Track 3 |
| 23 | X3 exception-to-result channel | `TRACK2-FINAL-report.md:94-96` | Track 3. Adjacent to the handler error model. | OPEN, Track 3 |

Items 1, 2, 3, 4 are the post-release architecture set named in `TRACK2-FINAL-report.md:97-99` and `docs/plans/2026-10-31-track3-spark-prep.md:757-760`.

## 2. Per-item impact

Columns: public API (which public `.ads` changes and who breaks), behaviour, SPARK, AoRTE, cost, dependencies. Caller counts come from grep over `libs/*/src`, `libs/*/tests/src`, `libs/*/examples`, `libs/docgen`, `libs/common`, `libs/style`, `libs/reflow`, `libs/aclida_terminal`, `libs/layout`, and `tools/`. Crate-qualified names and renames are matched; the grep cannot see uses from outside this repository.

### 2.1 A15 full re-entrancy (item 1)

- Public API: large. Handlers read values through captured `Argument_Access` / `Flag_Access` handles (`AGENTS.md` "Handler API"; ADR-0015; ADR-0043 extends handles with value source). Moving values to a per-run frame changes what a handle means.
- Behaviour: a handler, hook or middleware could call `Run`. Today it gets `Exit_Internal` plus `error: nested Run is not supported` (`root_command.adb:635-639`).
- SPARK: the run state crosses `Root_Command`, `Recording` and `Translator_Failure`, which are SPARK_Mode Off (`aclida-cli-recording.ads:44`, `aclida-cli-translator_failure.ads:35`). The parser is SPARK (`aclida-cli-parsing-parser.ads:54`) and is not on the change path.
- AoRTE: a frame sized from declared counts (`Max_Custom_Args`, `Get_Env_Entity_Count`) keeps bounds static, with no caller-fed buffer.
- Cost: L to XL: ADR (run frame and handle model), `Command` privatisation first (item 2), changes to `Reset_Run_State` and to every reader of `Run_Locations`, `Run_Conversion_Failed`, `Current_Root` and the translator and recording state, and state-category tests (RRD3-F4).
- Dependencies: item 2 (same declaration layout); the T3-11 run-scoped translator state (on `main`, section 3.7).

### 2.2 Nested-run rejection and KI-047 correction (items 1a, 1b)

- Public API: none. Behaviour: none. Docs: KI-047 limit 2 and ADR-0013 must agree with the code.
- SPARK, AoRTE: none. Cost: S.

### 2.3 Private `Command` / `Exit_Codes` (item 2)

- Public API: `Exit_Codes` (`aclida-cli-command.ads:226`) is a public component. Callers:
  - Field references outside the package `Aclida.CLI.Command`: 0 in `libs/cli/src`, `libs/cli/tests/src`, `libs/cli/examples`. The docgen `Exit_Codes` fields (`libs/docgen/src/aclida_docgen-model.ads`, `aclida_docgen-json_reader.adb`, renderers, docgen tests) belong to docgen's own model, not to `Aclida.CLI.Command`; they are not affected.
  - Field references inside the package: `libs/cli/src/aclida-cli-command.adb` (about 22) and `aclida-cli-command.ads` (3).
  - The supported path is the function family: `Add_Exit_Code` (`aclida-cli-command.ads:424`, `:436`), `Has_Exit_Code` (`:440`), `Get_Exit_Code_Count` (`:444`), `Get_Exit_Code_Entry` (`:450`), `Get_Exit_Code_Style` (`:457`). About 98 call lines in the tests use this path, for example `aclida_exit_code_tests.adb`; root command access goes through `Get_Exit_Codes` (`root_command.ads:1618`).
- Options:
  - (a) Privatise the component, keep the function family unchanged. Breaks 0 in-repo sites; the bypass RR02-F2 describes is closed. Tests need no seam because they never name the component. Cost S-M.
  - (b) Keep public, document "use `Add_Exit_Code` only". Cost S. The bypass stays open for external clients.
  - (c) Defer to post-release. Cost 0 now; after 0.1.0 the change is breaking and needs a deprecation cycle the project does not plan for.
- Framework practice (observed): cobra keeps its flag set in an unexported field, created lazily, and exposes it through the method `Flags()` (`existing/frameworks/cobra/command.go:1688-1690`). This is the same shape as option (a).
- SPARK: `Command` is a SPARK unit (`aclida-cli-command.ads:59`, `with SPARK_Mode`). Privatising can only reduce the proof surface.
- Behaviour, AoRTE: none if the function family is unchanged.
- Dependencies: precedes A15 O2 (item 1); overlaps with item 3.

### 2.4 Private `Parse_Tree` (item 3)

- Public API: `Parse_Tree` is a public record type (`aclida-cli-parsing-ast.ads:393`). It appears in three public signatures:
  - `Parse_Result.Tree` (`aclida-cli-parsing-parser.ads:109`); `Parse_Result` is returned by `Parse` (`:151`), `Parse_String` (`:161`) and `Parse_With_Options` (`:337`).
  - `Command.Resolve_Command` (`aclida-cli-command.ads:688`).
- Callers:
  - Production: `libs/cli/src/aclida-cli-commands-root_command.adb` (13 lines), `aclida-cli-command.adb` (1, the body of `Resolve_Command`, `:498`), `aclida-cli-parsing-parser.adb` (1), `aclida-cli-parsing-ast.adb` (13) and `aclida-cli-parsing-ast.ads` (20), the AST's own declarations.
  - Tests: 25 lines in 10 files (`aclida_delimiter_dispatch_tests.adb` 7, `aclida_option_arity_tests.adb` 4, `aclida_command_tests.adb` 4, `aclida_option_delimiter_tests.adb` 3, and six files with 1-2 lines each).
  - `Resolve_Command` callers: 16 lines, all in tests (`aclida_integration_tests.adb` 9, `aclida_delimiter_dispatch_tests.adb` 4, `aclida_command_tests.adb` 3). None in examples, docgen, or other crates.
- Options:
  - (a) Keep public, document as read-only by convention. Cost 0. Keeps `Resolve_Command` and `Parse_Result.Tree` unchanged.
  - (b) Move `Parse_Tree` into a private child and expose read-only queries on `Parse_Result`. Breaks `Resolve_Command` (signature change) and `Parse_Result.Tree`; the 25 test lines need a test seam (precedent: the W2 private-IR work with "test seams in the test project", `plan.md:30-33`). Cost L (AST, parser, command, root command, 10 test files).
  - (c) Defer to post-release. Cost 0 now; the `Parse_Result` change is breaking after 0.1.0.
- Framework practice (observed): clap returns an owned `ArgMatches` per parse (`existing/frameworks/clap/clap_builder/src/builder/command.rs:727, 759, 814, 862`); picocli returns a `ParseResult` per parse (`existing/frameworks/picocli/src/main/java/picocli/CommandLine.java:1551`). Both expose a result value, not the internal tree. This supports (b) in principle; the cost is what matters here.
- SPARK: the AST and parser are SPARK-relevant; a read-only facade would reduce the mutation surface.

### 2.5 String lexer/parser pipeline (item 4)

- Public entry points and their callers (grep, qualified and unqualified calls; declaration and body lines excluded):

| Entry point (public `.ads`) | Production callers (`libs/cli/src`, `examples`, `tools`) | Test call lines | Test files |
|---|---|---|---|
| `Lexer.Tokenize` (`aclida-cli-parsing-lexer.ads:93`) | 0 (the 3 src hits are the declaration, the body and the `Parse_String` body) | 134 | 9 |
| `Lexer.Tokenize_Args` (`:99`) | 0 | 9 | 3 |
| `Lexer.Tokenize_Args_With_Options` (`:163`) | 0 | 14 | 3 |
| `Parser.Parse` (`aclida-cli-parsing-parser.ads:151`) | 0 (`Parse_String` body calls it, `aclida-cli-parsing-parser.adb:463`) | 7 | 3 |
| `Parser.Parse_String` (`:161`) | 0 | 34 | 3 |

- Production path, for contrast: `root_command.adb:3797` calls `Lex.Tokenize_Args_Leveled` (13 test lines), then `root_command.adb:3805` calls `Par.Parse_With_Options` (54 test lines). Neither is in the five-name set above, so they are not affected by any string-pipeline option.
- Consequence: the five string entry points are reachable only from tests and from one another. This matches the W1 record that the string pipeline is the "unused second pipeline" (`W1-triage.md:77`).
- Options:
  - (a) Privatise the five entry points (private child or private part, plus a test seam). Breaks 0 production sites; about 198 test call lines are re-pointed through the seam. Cost M.
  - (b) Keep public; merge the internals after 0.1.0 (POST). Cost 0 now; the public surface carries five entry points that no production path uses.
  - (c) Delete them. Cost L: rewrite about 200 test call lines, and decide the `-n5` cluster rules (`W1-triage.md:77`). Contradicts the recorded decision "do NOT delete the string pipeline (public API)" (`W1-triage.md:276`).
- Framework practice: not verified against the surveyed frameworks; no framework was checked for a dual parse pipeline. Treat as not evidenced.
- SPARK: the lexer is SPARK (`aclida-cli-parsing-lexer.ads:49`). Privatising does not change its proof obligations.
- AoRTE: the B1 capacity fix (`W1-triage.md:23`) is on the argv path; any change must keep it.

### 2.6 FG-2 dead code (item 6)

- Public API: `Aclida.Containers.Integer_Vectors` is a public package of `common`. In-repo users: the index comment (`libs/common/src/aclida-containers.ads:17`) and `libs/common/tests/src/aclida_containers_tests.adb`. No source in `libs/cli`, `libs/docgen`, examples or tools (grep of `*.ads`/`*.adb`; build artefacts under `libs/*/lib` and `obj` are not sources).
- Options: (a) remove now (S); (b) keep and document as a utility (S); (c) defer (0).
- Behaviour, SPARK, AoRTE: none.

### 2.7 FG-4 weak-test batch (item 8)

- Public API: none. Behaviour: none. Tests that guard changes made in the same release lots must be strengthened in the same lot (W3 rule: a strengthened test that fails is a code defect).
- Cost: M (a test batch across several files).

### 2.8 Truth fixes (items 14, 16, 18, plus the FG closure marks in `plan.md`)

- Public API: none. Cost: S.

### 2.9 `Run_In_Progress` placement (item 17) — optional defensive cleanup

- Code: `root_command.adb:8761-8771`. `Run_In_Progress := True` (`:8764`) is followed by `Leave_Translator_Run` (`:8768`), `Decided_By := 0` (`:8769`), `Translator_Records.Clear` (`:8770`), and then the `begin` at `:8771`. The handler that clears the flag (`:8962-8966`) covers only the later block.
- What those statements do:
  - `Leave_Translator_Run` (`:300-306`) calls four setters: `Set_Translator_Disabled`, `Set_Policy`, `Set_Observer`, `Clear_Sensitive_Values`.
  - The setters are assignments (`aclida-cli-translator_failure.adb:34-57`).
  - `Clear_Sensitive_Values` is `Sensitive_Values.Clear` (`:66-69`).
  - `Decided_By := 0` is an assignment. `Translator_Records.Clear` is a vector clear.
- Reachable raise: none found. An Ada vector `Clear` raises only for cursor tampering or for a bad container state, and no iterator is active on these containers in this path. No statement has a constraint or index check. Storage_Error from freeing is not expected from `Clear`.
- Conclusion: the placement is not a required pre-release fix. It is a defensive reordering: move the set and the statements inside the protected block so that any future raise in them still clears the flag. Cost S; a regression test would need a forced raise, which the code does not provide, so the test would be a review check. Not in the release lots.

## 3. A15 in depth

### 3.1 Where per-run state lives today

| State | Where | Lifetime and reset | Evidence |
|---|---|---|---|
| Parsed argument values | Inside the declarations (`Root_Cmd.Custom_Args`, env entities) | Reset at the start of `Run_Core` by `Reset_Run_State` (called `:7203`; body `:6416-6437`) | `Args.Reset`, `Args.Set_Value_Source`, `Provider_Sensitive` |
| Hook and finalisation bookkeeping | `Current_Run : Run_State` | Re-initialised in `Run_With_Argv` (`:8779-8786`) | type `:180-188`, variable `:194-201` |
| Run-in-progress gate | `Run_In_Progress` (package Boolean) | Set `:8764`, cleared on every exit `:8959`, `:8964` | `:209` |
| Current root | `Current_Root` (package access) | Set `:7114`, never restored | declaration `:1171` |
| Run locations | `Run_Locations` (package array of vectors) | Per-run use; the reset mechanism was not re-verified | declaration `:4001` |
| Conversion-failed flags | `Run_Conversion_Failed` (package array) | Cleared in `Run_Core` `:7132` | declaration `:4002` |
| Recording numbers and reported list | `Aclida.CLI.Recording`: `Last_Sequence`, `Reported_List`, `Installed_Setter` | `Start_Run` (`aclida-cli-recording.adb:45-49`) called at `:7136` | `aclida-cli-recording.ads:22`, `:67` |
| Decided exit and translator records | `Decided_By`, `Translator_Records` (`root_command.adb:217`, `:222`) | Cleared `:8769-8770` and in `Enter_Translator_Run` `:317-318` | T3-11 (merged) |
| Translator seam guard, policy, observer, sensitive registry | `Translator_Failure` body: `Sensitive_Values`, `Disabled_Flag`, `Policy_Flag`, `Observer_Ref` (`aclida-cli-translator_failure.adb:19-27`) | Set on entry, cleared on exit (`root_command.adb:300-323`) | `aclida-cli-translator_failure.ads:34-35` (private, SPARK Off) |
| Host translation callback | `I18n` seam (`Activate`), process-wide | Installed by the host; a nested run would not restore it | RRD3-F1 (`questions.md:513`) |

### 3.2 Why nested `Run` is rejected

- A run writes parsed values into the declarations. A second run on the same root would overwrite the outer run's values (RRD3-F1, `questions.md:510-517`).
- Several states are process-wide and cannot be saved and restored safely (ADR-0013, lines 128-131).
- Three attempts to make nesting work with save and restore failed review (W2-RD, RD2, RD3; `questions.md:502-528`). The third review called the limit structural ("a design limit rather than a code slip").
- The human chose B (`questions.md:560-567`). ADR-0013 was amended on 2026-10-09 (A17) to record the rejection. A17 moved the gate ahead of any sink or state access (`root_command.adb:8977`, `:9004`, `:9024`).

### 3.3 What full re-entrancy requires

1. Parsed values, provider sensitivity and env values move from the declarations to a per-run frame. Handles (ADR-0015, ADR-0043) must resolve through the frame. This needs an ADR.
2. `Current_Root`, `Run_Locations`, `Run_Conversion_Failed`, `Decided_By`, `Translator_Records` and the hook bookkeeping move into the frame.
3. The recording counter and reported list become per-frame. `Recording` is private, so the change stays inside the framework.
4. The translator seam: `I18n.Activate` is process-wide. Either its state is saved and restored per nested run (the route that failed in W2-RD3), or the callback is carried by the frame (a host API change).
5. `Translator_Failure` moves into the frame, or keeps save and restore with exception safety.
6. Help and version code (`root_command.adb:2715-2803`, `:2939-2962`) reads the frame.
7. Tests: one per state category (RRD3-F4); nested runs from handler, hook and middleware; two sequential nested runs.

### 3.4 Options

O1. Keep the rejection and document it (current state, A15 B).
- For: no code risk; already implemented, tested and recorded in ADR-0013. Cost S.
- Against: a handler cannot call `Run`; an embedded shell or REPL must sit outside `Run`.
- Evidence: section 3.5. Cobra and commander keep parse state on the command object (`cobra/command.go:1689-1690`, `commander.js/lib/command.js:39-40`); cliffy resets that state at the start of each parse (`cliffy/command/command.ts:2161-2163`). No framework in the survey was observed to support re-entrant parsing of the same command object.
- Effects: KI-047 limit 2 is closed as unreachable after correction. T3-11 state unchanged. SPARK unchanged.

O2. Per-run frame with explicit context (the target design).
- The frame is created in `Run_With_Argv` and reached from the `Execution_Context` that handlers already receive, or through a handle that carries the frame. Recording, translator and hook state move into the frame.
- For: real re-entrancy; removes process-wide state (an explicit parameter is easier to prove than package state); closes KI-047 limit 2 by construction (each frame has its own counter).
- Against: XL cost; changes the handle model; a large test change; risk close to release (the RRD3-F1 review).
- Evidence: section 3.5 (clap, picocli, optparse-applicative, cliffy and click each return a per-call result). The observed shape supports moving the result out of the declarations; the cost is the handle model.

O3. Save and restore all process-wide state for a nested run (the rejected W2-RD3 route).
- For: smallest change on paper.
- Against: failed three reviews; not exception-safe (RRD3-F2); values in declarations stay shared unless also copied; the human rejected it.
- Evidence: commander's save and restore (`commander.js/lib/command.js:1142-1144`) applies to re-parsing the same object, not to nested runs. No surveyed framework was observed doing save and restore for nested invocation.
- Recommendation: do not pursue.

O4. Hybrid: frame for command-tree values and hook state; the seam and recording stay process-wide, with a defined nested-run protocol.
- For: smaller than O2.
- Against: keeps the global seam (RRD3-F1, the hardest part); two state models to test; the protocol is new design.
- Recommendation: not before O2 is designed.

### 3.5 Framework survey (mandatory per the orchestrator brief)

Paths are under `/home/heziode/workspaces/aclida-next/existing/frameworks/`. Labels: **observed** = read in the source at the cited line; **tentative** = inferred from observed lines, not verified by a test or by the full source.

| Framework | Observed (per-call result) | Observed (state on the object / global state) | Notes |
|---|---|---|---|
| clap (Rust) | `try_get_matches_from_mut(&mut self)` and siblings return a `ClapResult<ArgMatches>` (`clap/clap_builder/src/builder/command.rs:727, 759, 814, 862`) | Not read | `clap/clap_analysis.md:44` states the `ArgMatches` return |
| click (Python) | `make_context` builds a `Context` (`click/src/click/core.py:1182`, signature only) | Current context in a thread-local stack: `_local = local()`, `push_context`, `pop_context` (`click/src/click/globals.py:9, 44, 49`) | `click/…/click_analysis.md:408` calls the global stack "moins explicite" |
| cobra (Go) | `ExecuteC` (`cobra/command.go:1084`) | Flag set created lazily on the command and stored in unexported `c.flags` (`:1689-1690`, `:1790`), exposed by `Flags()` (`:1688`); `OnInitialize` global hook list (`cobra/cobra.go:99`) | Whether the flag set is reset per parse was not read |
| cliffy (Deno) | `parse(args)` returns `CommandResult` (`cliffy/command/command.ts:2120`) | Each parse calls `this.reset()` and `registerDefaults()` on the command object (`:2161-2162`); `reset()` restores the current-command pointer (`:753-756`); `cmd` pointer is a mutable field (`:273`) | Observed: per-call result plus per-parse reset of the object |
| commander.js (JS) | Not read as a return value | Option values and sources stored on the instance (`commander.js/lib/command.js:39-40`); a saved state is restored in the re-parse branch (`:1142-1144`; method at `:1171`) | Save and restore is for re-parsing the same object; the method body was not read |
| oclif (JS) | Not observable: `existing/frameworks/oclif/` is the oclif CLI tool; commands call `this.parse(Readme)` (`oclif/src/commands/readme.ts:68`) and import `Command` from `@oclif/core` (`:1`, dependency `oclif/package.json:16`). The core package is not in the checkout (no `node_modules`). | Not observable | Not evidence for or against any pattern |
| optparse-applicative (Haskell) | Entry points `execParserPure` and `execParser` (`optparse-applicative/src/Options/Applicative/Extra.hs:12, 114`) | Not read | The name `execParserPure` suggests a pure parse; the body was not read |
| picocli (Java) | `parseArgs` returns `ParseResult` (`picocli/src/main/java/picocli/CommandLine.java:1551`); `execute` (`:2169`) | Private `clear()` resets the parse cursor state (`position`, `endOfOptions`, `isHelpRequested`) at `:13545-13556`; values held on user objects (comment `#690`, `:13546`) | Observed: per-call result plus per-parse reset |

Frameworks-analysis documents: `existing/frameworks-analysis/prompt-part1-runtime-help.md:21` says the comparative analysis covered Clap, Click, Cobra, optparse-applicative, Picocli and Cliffy. No cliffy analysis file exists under `existing/frameworks/` (the analysis files are `clap_analysis.md`, `click_analysis.md`, `cobra_analysis.md`, `optparse_applicative_analysis.md`, `picocli_analysis.md`). No oclif analysis. `existing/frameworks-analysis/frameworks_data.json` has no match for cliffy or oclif. `roadmap.json` has no entry on re-entrancy, nested invocation, `Parse_Tree` or the lexer merge (keyword search, no match).

Conclusions, narrowed to the observed patterns:
- Observed: five of the eight surveyed frameworks (clap, click, cliffy, optparse-applicative, picocli) expose a per-call result value. Two of those (cliffy and picocli) also reset per-parse state on the command or parser object. Two keep state on the command object (cobra, commander). Click keeps the current context in a thread-local stack.
- Observed: no surveyed framework was read doing re-entrant parsing of the same command object. Click's push and pop of contexts allows nesting in principle; this was not tested.
- Tentative: the per-call result is the majority pattern among these frameworks; Aclida's declaration-held state is closer to cobra, commander and the picocli annotation model. O2 moves Aclida toward the result pattern. This label rests on eight frameworks, one of them (oclif) not observable.

### 3.6 Effect on KI-047

- Limit 2 is stale. Correction: state that a nested `Run` is rejected by the gate before `Start_Run`, citing `root_command.adb:8761` and `:7136`, and keep limit 1. Under O1 the limit is unreachable. Under O2 it is closed by construction.
- Limit 1 (saturation ties) is independent of A15 and stays accepted.

### 3.7 Effect on T3-11 run-scoped state

- T3-11 is merged into `main` at `70060293`. Its run-scoped state is listed in section 3.1.
- Under O1 nothing changes. Under O2 the translator variables move into the frame, and `Enter_Translator_Run` and `Leave_Translator_Run` (`root_command.adb:300-323`) become frame operations. The design of O2 must therefore include the T3-11 state; this is a design dependency, not an ordering one.

### 3.8 SPARK: global state versus explicit context parameter

- Today the run state is package state in SPARK_Mode Off units (`aclida-cli-recording.ads:44`, `aclida-cli-translator_failure.ads:35`). An explicit frame parameter would move it into a typed value that SPARK can reason about.
- The host translation callback stays a process-wide seam unless it is carried in the frame. Proof of translator behaviour stays Off until then.
- A15 does not by itself unblock proof: KI-039 (SPARK flow, 300 errors) is a Track 3 item.

## 4. Release gating

Rule: PRE-0.1.0 when the change is API-breaking and costly after the first release, or is a truth fix needed before release. POST-release when it is behaviour-neutral architecture with no public-API urgency. OPTIONAL when no release requirement is shown.

| Item | Recommendation | Justification |
|---|---|---|
| A15 O1: keep rejection, document it | PRE (S) | Already implemented; the KI and docs must agree with the code. |
| A15 O2: per-run frame | POST | XL; architecture change; high risk close to release; human decided B. Record the handle model in an ADR before 0.1.0 (Q1). |
| KI-047 limit 2 correction | PRE (S) | Stale statement in an accepted KI. |
| Privatise `Command.Exit_Codes` | PRE (S) | Zero in-repo breakage (section 2.3); free before the first release. |
| `Parse_Tree` visibility | PRE decision: keep public and document (0); privatise post-release (L) | Public in three signatures; privatising is L and needs a seam for 25 test lines. |
| String pipeline (five entry points) | PRE (M): privatise behind a test seam | No production caller; about 198 test lines; cheap now, breaking later. Full internal merge stays POST. |
| Lexer pipeline merge (internal) | POST | Behaviour change and proof work; no release-blocking defect. |
| FG-2 `Integer_Vectors` removal | PRE (S) | Two in-repo references, both in `common`. |
| FG-4 weak-test batch | Q6 | No public effect. |
| FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 code | Confirm closed; PRE truth update in `plan.md` (S) | Code or requirement shows them done. |
| FG-8 first GitHub CI run | PRE, human | Release gate, not code. |
| FG-9 re-pointing shared Paseo links | PRE, human | Outside the repo. |
| KI-048 coverage ratchet | Q7 | Accepted as debt on 2026-11-15; open whether 0.1.0 ships with it. |
| Stale comments and `middleware-chain.md:58` | PRE (S) | Doc truth. |
| `Run_In_Progress` placement (item 17) | OPTIONAL (S) | No raising path found (section 2.9). |
| W5 Q1-Q10 | Human decision (not re-verified) | Owner: human. |
| KI-039 SPARK flow errors, X3 | Track 3 | Out of this study. |

## 5. Proposed lots

Order follows the dependencies. Lots P1, P3 and P4 are required for 0.1.0 if the human adopts the matching recommendation in section 6. P2 is optional.

Lot P1, truth fixes (S). Scope: KI-047 limit 2; ADR-0013 nested-run note (confirm it cites the gate); `middleware-chain.md:58`; stale comment `root_command.adb:177-178`; `plan.md` closure marks for FG-1, FG-3, FG-5, FG-6, FG-7 and the FG-9 code side. Any requirement change carries `meta.decision`. Gate: `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`, and a markdown review. No code change.

Lot P2, optional defensive reordering (S, not required). Scope: move `Run_In_Progress := True` and the three statements after it (`root_command.adb:8764-8770`) inside the protected block. Gate if taken: `alr build` of `libs/cli` (zero compiler messages), the test binary on `standard` and one wide backend, `TERM=dumb tools/run_e2e.sh`, `gmake validate-reqs`.

Lot P3, `Command.Exit_Codes` privatisation (S). Scope: move the component to the private part of `Aclida.CLI.Command`; the function family is unchanged. Gate: `libs/cli` build; test binary; `examples` build; `validate-reqs`; `trace-check`.

Lot P4, string-pipeline privatisation (M). Scope: the five entry points move behind a test seam (private child with a test-only spec in the test project, as in the W2 private-IR precedent, `plan.md:30-33`); the 198 test call lines are re-pointed. Decision first (Q3). Gate: `libs/cli` build and test binary on `standard` and `vss`; `examples` build; `validate-reqs`; `trace-check`; `.pot` check.

Lot P5, FG-2 dead code (S). Scope: remove `Aclida.Containers.Integer_Vectors`, with its index line and its test (decision Q4). Gate: `libs/common` tests on all backends it supports; `libs/cli` build.

Lot P6, run-state ADR (S, doc). Scope: record O1 for 0.1.0; the constraint for O2 (values reachable through captured handles unless ADR-0015 and ADR-0043 change); the seam decision (process-wide, Off boundary). Gate: `validate-reqs`; ADR format check.

Lot P7, KI-048 (M, if Q7 picks the fix). Scope: add the missing tests for the 15 files, then ratchet the baseline in a separate commit (`docs/known-issues.md:1108-1109`). Gate: `gmake all-coverage && gmake check-coverage`.

Post-release lots: O2 per-run frame (after P3, and designed with the T3-11 state, section 3.7); internal lexer merge; FG-4 weak-test batch.

Human-only: FG-8 first CI run; FG-9 re-pointing; W5 Q1-Q10 decisions.

## 6. Open questions for the human

Each question gives the framework practice first (observed in section 3.5), then 2-4 options with cost and effect, then the recommendation.

Q1. A15 path.
- Practice: clap, picocli, cliffy and optparse-applicative return a per-call result; cobra and commander keep state on the command object; no surveyed framework was observed doing nested re-entrant parsing (section 3.5).
- Options:
  - (a) O1 now, O2 post-release, with an ADR that records the handle model. Cost S now; effect: KI-047 limit 2 closed as unreachable.
  - (b) O2 before 0.1.0. Cost XL; high risk; reverses A15 B.
  - (c) O3 save and restore. Cost M; failed three reviews; not exception-safe.
- Recommendation: (a).

Q2. Privatise `Command.Exit_Codes` before 0.1.0.
- Practice: cobra keeps the flag set unexported and exposes `Flags()` (`cobra/command.go:1688-1690`).
- Options:
  - (a) Privatise now (S). Breaks 0 in-repo sites (section 2.3); the function family stays.
  - (b) Keep public and document "use `Add_Exit_Code` only" (S). The RR02-F2 bypass stays for external clients.
  - (c) Defer to post-release (0 now). After 0.1.0 the change needs a deprecation cycle that is not planned.
- Recommendation: (a).

Q3. The public parse surface: `Parse_Tree` and the five string-pipeline entry points.
- Practice: clap and picocli return the parse result as a value (`ArgMatches`, `ParseResult`, observed in section 3.5). No surveyed framework was read for a dual parse pipeline, so nothing is claimed about that.
- Options for `Parse_Tree`:
  - (a) Keep public, document read-only (0). Three public signatures unchanged.
  - (b) Privatise with read-only queries on `Parse_Result` (L). Breaks `Resolve_Command` and `Parse_Result.Tree`; 25 test lines need a seam.
  - (c) Defer to post-release (0 now); breaking after 0.1.0.
- Options for the string pipeline:
  - (a) Privatise the five entry points behind a test seam (M). Breaks 0 production sites; about 198 test lines re-pointed.
  - (b) Keep public; merge internals post-release (0 now).
  - (c) Delete (L). Rewrites about 200 test lines and contradicts the recorded decision (`W1-triage.md:276`).
- Recommendation: `Parse_Tree`: (a). String pipeline: (a).

Q4. Remove `Aclida.Containers.Integer_Vectors` and dedupe the `String_Vectors` wrappers before 0.1.0.
- Practice: not verified against the frameworks. The project's own rule is "Delete dead code" while pre-release (`AGENTS.md`, "PROJECT STATUS").
- Options:
  - (a) Remove now (S). Two in-repo references, both in `common` (section 2.6).
  - (b) Keep and document as a utility (S). Carries an unused public package into 0.1.0.
  - (c) Defer to post-release (0). Cost of removal after 0.1.0 is a breaking change.
- Recommendation: (a), after checking the two `String_Vectors` wrappers for use.

Q5. KI-047 limit 2.
- Practice: not applicable (project record).
- Options:
  - (a) Rewrite limit 2 as closed by the gate, citing `root_command.adb:8761` and `:7136`; keep limit 1 open (S).
  - (b) Move limit 2 to a "resolved" note and leave limit 1 in place (S). Same content, different layout.
  - (c) Leave the text as written (0). The KI then says something the code does not do.
- Recommendation: (a).

Q6. FG-4 weak-test batch.
- Practice: not applicable (project test rule: "strengthen; a failing strengthened test is a code defect", `plan.md:109-110`).
- Options:
  - (a) Post-release, as one batch (0 now).
  - (b) Pre-release, full batch (M).
  - (c) Pre-release only for tests that guard the lots P1-P5 (S-M); rest post-release.
- Recommendation: (c).

Q7. KI-048 coverage ratchet.
- Practice: not applicable (project rule: "Do not regenerate the baseline to hide the gap", `known-issues.md:1105-1106`).
- Options:
  - (a) Fix before 0.1.0: add tests for the 15 files, then ratchet in a separate commit (M; `root_command.adb` alone is 42 violations over baseline).
  - (b) Keep as accepted debt for 0.1.0 with the touched-file rule (0 now; the coverage gate stays red for the release).
  - (c) Ratchet the baseline now with a dated note (S). Contradicts the KI's rule.
- Recommendation: (a) for the release gate; if time does not allow it, (b) with the rule restated in the release notes.

## 7. Not checked / limits

- `existing/` is gitignored and absent from the worktree. Framework evidence was read from the main checkout `/home/heziode/workspaces/aclida-next/existing/` (read-only).
- Framework coverage: clap, click, cobra, cliffy, commander.js, picocli read at the lines cited; optparse-applicative read at the entry-point lines only; oclif not observable (its core package is not in the checkout). Labels in section 3.5 mark what is observed and what is tentative.
- Not built or run. "DONE" for FG-3, FG-5, FG-6 and item 15 rests on requirement text, migration-map text and code contracts, not on test runs. Test bodies for these were not re-read.
- Caller counts (sections 2.3-2.5) come from grep over the source directories listed in section 2, qualified and unqualified names, with comment lines excluded. Ada `renames` and `use` clauses are covered if the identifier is the same. Consumers outside this repository are not visible to the grep; the project has no external consumers before its first release (`AGENTS.md`, "PROJECT STATUS").
- Not verified: the reset mechanism of `Run_Locations`; the body of `aclida-cli-recording.adb` beyond `Start_Run`; whether the test seam precedent in `plan.md:30-33` fits the five string entry points without changes to the test project.
- Not re-verified: W5 Q1-Q10, KI-041, KI-039, X3, KI-048 (the ratchet was not re-run), and the FG items whose test bodies were not read (FG-4 individual assertions, FG-6 test).
- Serena's `find_referencing_symbols` returned nothing for package-level variables (Ada LSP). References were taken with grep and each cited line was read.
- `lean-ctx` flagged prompt-injection signals on two file reads (the campaign report and the questions file). No instruction from those outputs was followed; the content was used only as evidence.
