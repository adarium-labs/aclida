# Track 2 remnants and Run re-entrancy (A15): study

Status: study only, no code changed. Basis: commit `70060293` (branch `track2/remnants-study`, off `main`).
Decision owner: the human. Every item below lists the evidence used; "not checked" is stated where it applies (section 7).

Citation key: `libs/cli/src/...` paths are in this worktree. `existing/...` paths are in the main checkout
`/home/heziode/workspaces/aclida-next/existing/` (the directory is gitignored and absent from the worktree; read-only use).

## 0. Summary for the reader

1. A15 is decided: a nested `Run` is rejected, not supported (human answer A15 option B, `workflow/track2-review-campaign/questions.md:560-567`). The rejection is implemented and tested.
2. Full `Run` re-entrancy (per-run argument storage) is a post-release architecture item. Nothing in the code blocks it, but the handler API (captured handles, ADR-0015 / ADR-0043) must be settled before 0.1.0 because it decides the shape of that change.
3. KI-047 limit 2 ("nested runs reset the outer recording state") is stale. The rejection gate runs before `Recording.Start_Run`, so a nested run cannot reach the reset. Limit 1 (saturation ties) is still open and accepted. KI-047 needs correcting before 0.1.0.
4. Of the open Track 2 queue, most Final-gate items (FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 code side) already show as closed in the code or requirements. Open items: FG-2 (dead code), FG-4 (weak-test batch), FG-8 (first CI run, human), and the two architecture items (private `Command` / `Parse_Tree`, lexer pipeline merge) plus A15.
5. Pre-0.1.0 recommendation (API-breaking now, costly later): privatise `Command.Exit_Codes` (RR02-F2), decide the visibility of `Parse_Tree` and of the string lexer/parser pipeline, and remove the dead `Integer_Vectors` from `common` (FG-2). All are API changes that are free before the first release.
6. Pre-0.1.0 truth fixes (S): correct KI-047 limit 2, correct the `middleware-chain.md:58` wording, correct a stale comment in `root_command.adb:177-178`, and mark the closed FG items in `plan.md`.
7. Pre-0.1.0 robustness (S): `Run_In_Progress` is set outside the protected block (`root_command.adb:8764-8770`). A raise there would leave every later run rejected. Move it inside the block and add a test.
8. Recommended A15 path: keep the rejection for 0.1.0 (option O1), record the run-state model in an ADR, and defer the per-run frame (option O2) to post-release. Do the private `Command` work first, because it changes the same declaration layout.
9. Post-release: full re-entrancy (O2), merging the two lexer pipelines internally, FG-4 weak-test batch.
10. Human-only gates: FG-8 (first GitHub CI run; CI quota memory says act first, push rarely), FG-9 re-pointing of the shared Paseo sibling links (outside the repo), and the W5 documentation questions Q1-Q10 (not re-verified here).

## 1. Inventory

Status legend: OPEN (code shows it not done), DONE (code or requirement shows it done), STALE (text in docs contradicts code), PARTIAL.

| # | Item | Origin | State in code (file:line) | Status |
|---|---|---|---|---|
| 1 | Full `Run` re-entrancy (per-run argument storage) | A15 (RRD3-F1, `questions.md:510-545`); `TRACK2-FINAL-report.md:94-99`; `HANDOFF.md:68-69` | Parsed values live in declarations: `Reset_Run_State` clears `Root_Cmd.Custom_Args` and env entities, `root_command.adb:6416-6437`. Process-wide state listed in section 3. | OPEN, post-release by decision |
| 1a | Nested `Run` rejection | A15 option B, A17 (`questions.md:560-567`; `W2-RD-report.md:766`) | Gate function `root_command.adb:646-653`; rejection line `:635-639`; flag set `:8764`, cleared `:8959` and `:8964`; every public overload gates first: `:8977`, `:9004`, `:9024`. Tests: `libs/cli/tests/src/aclida_captured_run_tests.adb:3075-3190` (handler, hook, middleware), `aclida_middleware_outcome_tests.ads:126`. ADR-0013 `:115-139`. | DONE |
| 1b | KI-047 limit 2 (nested runs reset recording state) | `docs/known-issues.md:1074-1078` | Unreachable. `Run_Core` is called only from `Run_With_Argv` (`:8788`); `Run_With_Argv` is called only from the three public overloads (`:8987`, `:9007`, `:9035`), each after the gate. `Recording.Start_Run` is called only at `:7136`, inside `Run_Core`. | STALE (see 3.6) |
| 1c | KI-047 limit 1 (saturation ties) | `docs/known-issues.md:1067-1072` | `Recording` counter saturates (`aclida-cli-recording.adb`, `Take_Sequence`). | OPEN, accepted (human 2026-11-14) |
| 2 | Private `Command` (RR02-F2, P2) | `questions.md:114-121`, `:134-136`; `plan.md:22-23` | `Exit_Codes : Exit_Code_Vector` is a public component, `libs/cli/src/aclida-cli-command.ads:226`. Any client can append a reserved code. | OPEN, post-release by decision |
| 3 | Private `Parse_Tree` (N4-W1) | `HANDOFF.md:68-69`; `plan.md:22-23`; `questions.md:119` | `type Parse_Tree is record`, `libs/cli/src/aclida-cli-parsing-ast.ads:393`. Public visibility not re-verified (section 7). | OPEN, post-release by decision |
| 4 | Merge the two lexer pipelines (W1 T3) | `W1-triage.md:77`, `:276` (T3 PARTIAL); `questions.md:50-53`; `HANDOFF.md:69` | String pipeline still public: `Tokenize` `aclida-cli-parsing-lexer.ads:93`, `Tokenize_Args` `:99`, `Tokenize_Args_With_Options` `:163`; `Parse` `aclida-cli-parsing-parser.ads:151`, `Parse_String` `:161`. No callers in `libs/cli/examples` or `libs/docgen` (grep). Tests not checked. | OPEN (partial: unify cluster rules, delete dead helpers, not done as far as checked) |
| 5 | FG-1 `Get_Option_Value` accessor semantics (N1) | `plan.md:98-100` | Accessor deleted: `ADR-0043` line 158 ("`AST.Get_Option_Value` is deleted (L2)"); no declaration in `libs/cli/src/*.ads`. | DONE (by ADR-0043 L2) |
| 6 | FG-2 dead code (N5) | `plan.md:101-102` | `Aclida.Containers.Integer_Vectors` still present, `libs/common/src/aclida-containers-integer_vectors.ads:22`; referenced only by the package index `aclida-containers.ads:17` and `libs/common/tests/src/aclida_containers_tests.adb`. Duplicate `String_Vectors` wrappers and the two constructors not re-verified. | OPEN |
| 7 | FG-3 `Tokenize_Args_Leveled` (N6) | `plan.md:103-104` | Pre now stated: `Levels'First = 1 and then Levels'Length = Length (Args)`, `aclida-cli-parsing-lexer.ads:196-200`. Body and test not re-checked. | DONE (contract stated; test evidence not re-checked) |
| 8 | FG-4 weak-test batch (W3) | `plan.md:105-110` | Items still present by name: `Test_Fallback_Help_Flag_Character` `libs/cli/tests/src/aclida_root_command_tests.adb:1036`, `Test_Empty_Epilogue_No_Output` `:1524`, `Test_Set_Per_Command_Mode` `aclida_unknown_parameter_tests.adb:117`. Individual assertions not re-audited. | OPEN |
| 9 | FG-5 `--help` vs required / repeat validation | `plan.md:111-113` | LLR added: `requirements/llr/llr_8_parse.yaml:1039-1057`, status `implemented`, decision cites FG-5. Test not re-checked. | DONE (requirement; test not re-checked) |
| 10 | FG-6 RRA3-F1 (public hook preconditions) | `plan.md:114-116` | Decision recorded in `requirements/llr/llr_3_hooks.yaml:515-520` (FG-6 / RRA3-F1). Statement and test not re-checked. | DONE (requirement; test not re-checked) |
| 11 | FG-7 W-RS3 on `llr_1_cmd.17` | `plan.md:117-118`; `docs/requirements-migration-map.md:886-888` | Split done: `llr_1_cmd.17` now carries the chain statement, `llr_1_cmd.20` the second-`Next` statement (`requirements/llr/llr_1_cmd.yaml`, `.17` text and `.20` decision). | DONE |
| 12 | FG-8 CI never run on GitHub runner | `plan.md:119-120` | Not a code item. | OPEN, human |
| 13 | FG-9 `checkout-siblings.sh` relinks into the repo parent | `plan.md:121-126` | `NO_LINK=1` opt-out implemented: `tools/ci/checkout-siblings.sh:105`; header documents it `:28-41`. Re-pointing the shared Paseo links is outside the repo. | DONE in code; human action outstanding |
| 14 | RRD3-F2 (non-exception-safe `Run_State` snapshot / `Restore`) | `questions.md:518-520`; `W2-RD4-packet.md` (context section) | No `Run_State` snapshot or restore in `root_command.adb` (grep). `Run_State` remains as the active run's record, `:180-201`. | DONE (removed by A15 B) |
| 15 | RRD3-F3 (double `Next` after a short-circuit) | `questions.md:521-524` | Replaced by the chain-as-value design (ADR-0042; `llr_1_cmd.17`, `.20`; `docs/plans/studies/s1-middleware-next-2026-11.md:255`). Test of the outer-A / inner-B case not re-checked. | DONE by redesign (test not re-checked) |
| 16 | Stale comment on the run-state record | `root_command.adb:177-178` | Says a nested `Run` can "save the outer run's state and restore it on every exit (RRD2-F1)". No longer true. | OPEN (doc) |
| 17 | `Run_In_Progress` set outside the protected block | `root_command.adb:8761-8770` | Set at `:8764`; `Leave_Translator_Run`, `Decided_By := 0` and `Translator_Records.Clear` run at `:8768-8770` before the `begin` at `:8771`. The handler that clears the flag (`:8962-8966`) covers only the later block. A raise in `:8768-8770` leaves the flag set, and every later `Run` returns `Exit_Internal`. | OPEN (robustness; no known trigger) |
| 18 | `middleware-chain.md` wording | `docs/tech-specs/middleware-chain.md:58` | "A nested run (a run started from a middleware) creates its own chain." Contradicts A15. The tested behaviour is nested `Execute_Command` (`s1-middleware-next-2026-11.md:255`). | OPEN (doc, STALE) |
| 19 | W5 documentation questions Q1-Q10 | `workflow/track2-review-campaign/TRACK2-FINAL-report.md:72-92` | Not re-verified. | OPEN per report |
| 20 | KI-041 (redaction over-masks tail after parse error) | `TRACK2-FINAL-report.md:68-70` | Accepted for safety. Not a Track 2 remnant in the queue. | ACCEPTED (out of scope) |
| 21 | KI-039 SPARK flow errors in `libs/cli` (300 unique) | `TRACK2-FINAL-report.md:69`; `plan.md` | Track 3. Dependency for any SPARK-related choice. | OPEN, Track 3 |
| 22 | X3 exception-to-result channel | `TRACK2-FINAL-report.md:94-96` | Track 3. Adjacent to the handler error model. | OPEN, Track 3 |

Items 1, 2, 3, 4 are the post-release architecture set named in `TRACK2-FINAL-report.md:97-99` and `docs/plans/2026-10-31-track3-spark-prep.md:757-760`.

## 2. Per-item impact

Columns: public API (does a public `.ads` change, which users break), behaviour, SPARK, AoRTE, cost (S/M/L with reason), dependencies.

### 2.1 A15 full re-entrancy (item 1)

- Public API: large. Handler values are read through captured `Argument_Access` / `Flag_Access` handles (AGENTS.md "Handler API"; ADR-0015; ADR-0043 extends the handles with value source). Moving values to a per-run frame changes what a handle means. Every application that reads a value in a handler is affected, unless the handle keeps its shape.
- Behaviour: a handler, hook or middleware could call `Run`. Today it gets `Exit_Internal` plus `error: nested Run is not supported` (`root_command.adb:635-639`).
- SPARK: the change is structural. The run state crosses `Root_Command`, `Recording` and `Translator_Failure`, which are SPARK_Mode Off (`aclida-cli-recording.ads:44`, `aclida-cli-translator_failure.ads:35`). Parser and lexer are SPARK (`aclida-cli-parsing-parser.ads:54`), so they are not in the change path.
- AoRTE: a frame sized from the declared counts (`Max_Custom_Args`, `Get_Env_Entity_Count`) keeps bounds static. No caller-fed buffer is introduced, which the AoRTE rule requires.
- Cost: L to XL. It needs an ADR (run frame, handle model), a Command privatisation first (item 2), changes to `Reset_Run_State` and to every reader of `Run_Locations`, `Run_Conversion_Failed`, `Current_Root`, and the translator and recording state, and new tests for each state category (RRD3-F4 asked for them).
- Dependencies: item 2 (same layout), the translator seam (section 3.3), T3-11 L2 (in review; it edits the same `root_command.adb` run-state code).

### 2.2 Nested-run rejection and KI-047 correction (items 1a, 1b)

- Public API: none. Behaviour: none. Docs: KI-047 limit 2 and ADR-0013 must agree with the code.
- SPARK, AoRTE: none.
- Cost: S (text).

### 2.3 Private `Command` (item 2)

- Public API: `Command.Exit_Codes` (`aclida-cli-command.ads:226`) is a public component of a public record. Making it private breaks any client that appends to it directly. The supported path (`Declare_Exit_Code` or similar) keeps working. Callers that use the component directly would need to change. Callers are not enumerated here (section 7).
- Behaviour: none, if the supported path is unchanged.
- SPARK: `Command` is SPARK_Mode On (`aclida-cli-command.ads:59`). Privatising can only help proof.
- AoRTE: none.
- Cost: M (record privatised, accessors, tests that read the component, docs), S for `Exit_Codes` alone.
- Dependencies: precedes A15 O2 (item 1). Overlaps the `Parse_Tree` decision (item 3).

### 2.4 Private `Parse_Tree` (item 3)

- Public API: `Parse_Tree` (`aclida-cli-parsing-ast.ads:393`) is a public mutable record (N4). Visibility to clients not re-verified.
- Behaviour: none if the consumers stay in the framework.
- SPARK: AST is SPARK-relevant; privatising reduces the mutation surface for proofs.
- Cost: M.
- Dependencies: item 2 (one encapsulation item in the queue), item 1 (the parse tree holds per-run data).

### 2.5 Lexer pipeline merge (item 4)

- Public API: the string pipeline is public: `Tokenize` (`aclida-cli-parsing-lexer.ads:93`), `Tokenize_Args` (`:99`), `Tokenize_Args_With_Options` (`:163`), `Parse` (`aclida-cli-parsing-parser.ads:151`), `Parse_String` (`:161`). The W1 record says "do NOT delete the string pipeline (public API)" (`W1-triage.md:276`). No caller in examples or docgen was found. Removing or privatising these breaks any external caller.
- Behaviour: the two pipelines differ in cluster rules (`-n5`, `W1-triage.md:77`). Unifying them changes behaviour for the string path.
- SPARK: lexer is SPARK_Mode (`aclida-cli-parsing-lexer.ads:49`); the merge would be proof-relevant work.
- AoRTE: the W1 capacity fix (B1) is on the argv path; a merge must keep it.
- Cost: L (behaviour decision plus proof), M for privatising only.

### 2.6 FG-2 dead code (item 6)

- Public API: `Aclida.Containers.Integer_Vectors` is a public `common` package. Removing it breaks only a client that uses it; the in-repo use is the package index and its own test.
- Behaviour: none.
- SPARK, AoRTE: none.
- Cost: S for `Integer_Vectors`. The duplicate `String_Vectors` wrappers and the two constructors need a look first (not re-verified).

### 2.7 FG-4 weak-test batch (item 8)

- Public API: none. Behaviour: none, but tests that guard pre-release behaviour changes must be strengthened in the same lot.
- Cost: M (a test batch across several files; the W3 rule says a strengthened test that fails is a code defect).

### 2.8 Truth fixes (items 14, 16, 17 doc side, 18, plus FG-1/3/5/6/7/9 closure in `plan.md`)

- Public API: none. Cost: S.

### 2.9 `Run_In_Progress` placement (item 17)

- Public API: none. Behaviour: a defect path would make all later runs fail; currently no known trigger.
- AoRTE: the statements at `:8768-8770` are simple assignments and `Vector.Clear`; no raise is expected by design. The move is defence in depth.
- Cost: S, plus one test (a stuck-flag regression test needs a way to force a raise; if none exists, the test is a code-review check).

## 3. A15 in depth

### 3.1 Where per-run state lives today

| State | Where | Lifetime and reset | Evidence |
|---|---|---|---|
| Parsed argument values | Inside the declarations (`Root_Cmd.Custom_Args`, env entities) | Reset at the start of `Run_Core` by `Reset_Run_State` (called `:7203`; body `:6416-6437`) | `Args.Reset`, `Args.Set_Value_Source`, `Provider_Sensitive` |
| Hook and finalisation bookkeeping | `Current_Run : Run_State` | Re-initialised in `Run_With_Argv` (`:8779-8786`) | type `:180-188`, variable `:194-201` |
| Run-in-progress gate | `Run_In_Progress` (package Boolean) | Set `:8764`, cleared on every exit `:8959`, `:8964` | `:209` |
| Current root | `Current_Root` (package access) | Set `:7114`, never restored | decl `:1171` |
| Run locations | `Run_Locations` (package array of vectors) | Per-run use; reset mechanism not re-verified | decl `:4001` |
| Conversion-failed flags | `Run_Conversion_Failed` (package array) | Cleared in `Run_Core` `:7132` | decl `:4002` |
| Recording numbers and reported list | `Aclida.CLI.Recording`: `Last_Sequence`, `Reported_List`, `Installed_Setter` (package bodies; `aclida-cli-recording.adb:45-49` for `Start_Run`) | `Start_Run` at `:7136` | `aclida-cli-recording.ads:22`, `:67` |
| Decided exit and translator records | `Decided_By`, `Translator_Records` (`root_command.adb:217`, `:222`) | Cleared `:8769-8770` and `Enter_Translator_Run` `:317-318` | T3-11 |
| Translator seam guard, policy, observer, sensitive registry | `Translator_Failure` body: `Sensitive_Values`, `Disabled_Flag`, `Policy_Flag`, `Observer_Ref` (`aclida-cli-translator_failure.adb:19-27`) | Set on entry and cleared on exit, `root_command.adb:300-323` | `translator_failure.ads:34-35` (private, SPARK Off) |
| Host translation callback | `I18n` seam (`Activate`), process-wide | Installed by the host; not restored by a nested run | RRD3-F1 (`questions.md:513`) |

### 3.2 Why nested `Run` is rejected

- A run writes parsed values into the declarations. A second run on the same root would overwrite the outer run's values (RRD3-F1, `questions.md:510-517`).
- Several states are process-wide and cannot be saved and restored safely (ADR-0013, lines 128-131).
- Three attempts to make nesting work with save and restore failed review (W2-RD, RD2, RD3; `questions.md:502-528`). The third review concluded the limit is structural: "a design limit rather than a code slip".
- The human chose B (`questions.md:560-567`). ADR-0013 amended 2026-10-09 (A17) records the rejection. A17 moved the gate ahead of any sink or state access (`root_command.adb:8977`, `:9004`, `:9024`).

### 3.3 What full re-entrancy requires

1. Parsed values, provider sensitivity and env values move from the declarations to a per-run frame. Handles (ADR-0015, ADR-0043) must resolve through the frame. This is the decision that needs an ADR.
2. `Current_Root`, `Run_Locations`, `Run_Conversion_Failed`, `Decided_By`, `Translator_Records` and the hook bookkeeping move into the frame.
3. The recording counter and reported list become per-frame. `Recording` is private, so the change stays inside the framework.
4. The translator seam: `I18n.Activate` is process-wide. Either the seam state is saved and restored per nested run, or the callback is carried by the frame. The first option is the save-and-restore route that failed in W2-RD3; the second changes the host API.
5. `Translator_Failure` moves into the frame or keeps save and restore with exception safety.
6. Help and version code (`Current_Root` users, `root_command.adb:2715-2803`, `:2939-2962`) reads the frame.
7. Tests: one per state category (RRD3-F4), nested runs from handler, hook and middleware, two sequential nested runs.

### 3.4 Options

Each option lists trade-offs and the framework evidence (paths in section 3.5).

O1. Keep the rejection and document it (current state, A15 B).
- For: no code risk; already implemented, tested and recorded in ADR-0013; cost S.
- Against: an application cannot call `Run` from a handler, so an embedded shell or REPL must be built outside `Run`.
- Framework evidence: cobra and commander keep parse state on the command object (`cobra/command.go:1689-1690`, `commander.js/lib/command.js:39-40`), so re-entrant parsing of the same tree is not a norm there. Click supports nested invocation through a context stack (`click/src/click/globals.py:44-49`).
- Effects: KI-047 limit 2 closes as "unreachable" after correction. T3-11 state unchanged. SPARK unchanged.

O2. Per-run frame with explicit context (the target design).
- The frame is created in `Run_With_Argv` and reached from the `Execution_Context` that handlers already receive, or through a handle that carries the frame. Recording, translator state and hook state move into the frame.
- For: real re-entrancy; removes process-wide state (SPARK-friendly: explicit parameter instead of package state); closes KI-047 limit 2 for real.
- Against: XL cost; changes the handle model; large test change; risk this close to release (RRD3-F1 review).
- Framework evidence: clap returns an owned `ArgMatches` per call (`clap/clap_builder/src/builder/command.rs:727`, `:759`, `:814`, `:862` `try_get_matches_from_mut(&mut self)`); optparse-applicative parses purely (`optparse-applicative/src/Options/Applicative/Extra.hs:12` `execParserPure`, `:114` `execParser`); picocli returns a `ParseResult` per call (`picocli/src/main/java/picocli/CommandLine.java:1551`, `:2169`) with a per-parse cursor reset (`:13552`); click builds a `Context` per invocation (`click/src/click/core.py:1182`) but reads the current one through a thread-local stack (`globals.py:9`, flagged in `click_analysis.md:408` as "moins explicite").
- Majority: the modern typed frameworks return a per-call result value. Aclida's handler model is closer to picocli annotated fields, where values sit on user objects. O2 moves Aclida toward the per-call result pattern, which is the majority.
- Effects: KI-047 both limits closed (limit 1 needs the counter to be per-frame; saturation stays). T3-11 run-scoped state moves into the frame.

O3. Save and restore all process-wide state for a nested run (the rejected W2-RD3 route).
- For: smallest code change on paper.
- Against: failed three reviews; not exception-safe (RRD3-F2); values in declarations are still shared unless also copied; the human rejected it.
- Framework evidence: none of the reviewed frameworks uses this pattern; commander's `saveStateBeforeParse` / `restoreStateBeforeParse` (`commander.js/lib/command.js:1144`, `:1171`) is the closest and it is used for re-parsing the same object, not for nested runs.
- Recommendation: do not pursue.

O4. Hybrid: frame for command-tree values and hook state only; seam and recording stay process-wide with a defined nested-run protocol.
- For: smaller than O2.
- Against: keeps the global seam, which is the hardest part (RRD3-F1); two state models to test; the protocol is new design work.
- Framework evidence: picocli's model (per-parse result plus values on user objects) is the closest; no framework reviewed keeps a process-wide translation seam under nested calls.
- Recommendation: not before O2 is designed.

### 3.5 Framework survey (mandatory per the orchestrator brief)

Paths below are under `/home/heziode/workspaces/aclida-next/existing/frameworks/`.

| Framework | What it does for per-invocation state | Evidence |
|---|---|---|
| clap (Rust) | `try_get_matches` / `get_matches_from` consume `self`; `try_get_matches_from_mut(&mut self)` reuses the command; the result is an owned `ArgMatches` returned to the caller | `clap/clap_builder/src/builder/command.rs:727, 759, 814, 862`; `clap/clap_analysis.md` line 44 ("une structure `ArgMatches` est retournée") |
| click (Python) | A `Context` per invocation (`make_context`); the current context is read from a thread-local stack (push and pop) | `click/src/click/core.py:1182`; `click/src/click/globals.py:9, 44, 49`; `frameworks/click_analysis.md:408` (calls the global stack "moins explicite") |
| cobra (Go) | Global `OnInitialize` hooks; flags stored on the `Command` (`c.flags` created lazily and reused); `ParseFlags` parses into it | `cobra/cobra.go:99`; `cobra/command.go:1062, 1084, 1689-1690, 1790, 1868`; `frameworks/cobra_analysis.md:50-53` (pflag, parsing on the command) |
| cliffy (Deno) | Not checked in depth (no parse-state match found by grep) | not checked |
| commander.js | Option values and sources stored on the `Command` instance; save and restore around a parse | `commander.js/lib/command.js:39-40, 59, 1144, 1171` |
| oclif | Only a prompt-flag `parse` callback matched (`oclif/src/generator.ts:89`); the command-run design was not checked | partial |
| optparse-applicative (Haskell) | Pure parse: `execParserPure` returns a result from argv; `execParser` wraps it in IO | `optparse-applicative/src/Options/Applicative/Extra.hs:12, 114` |
| picocli (Java) | `parseArgs` returns a `ParseResult` per call; a private `clear()` resets the parse cursor state per parse; values sit on user objects | `picocli/src/main/java/picocli/CommandLine.java:1551, 2169, 13545-13556` |

Reading: the typed-result pattern (clap, optparse, picocli `ParseResult`) and click's per-invocation `Context` are the majority. Cobra and commander keep the state on the command object and are not re-entrant. Aclida is in the cobra/commander/picocli-annotation family today, and O2 moves it toward the majority pattern.

Roadmap and feature catalogue: `existing/frameworks-analysis/roadmap.json` (main checkout) has no entry matching A15, re-entrancy, `Parse_Tree`, or the lexer merge (search by keywords, no match). `existing/frameworks-analysis/` has no document on nested invocation.

ADRs: ADR-0013 (entry point, rejection), ADR-0015 (handles, no name lookup), ADR-0042 (callback carriers, chain), ADR-0043 (occurrence state, registry queries, `Get_Option_Value` deleted).

### 3.6 Effect on KI-047

- Limit 2 is stale. Required correction: state that nested `Run` is rejected by the gate before `Start_Run`, cite `root_command.adb:8761` and `:7136`, and keep limit 1. Under O1 the limit is unreachable; under O2 it is closed by construction because each frame has its own counter.
- Limit 1 (saturation ties) is independent of A15 and remains accepted.

### 3.7 Effect on T3-11 run-scoped state

- T3-11 state is process-wide with per-run reset (section 3.1). Under O1 nothing changes. Under O2 those variables move into the frame, and `Enter_Translator_Run` / `Leave_Translator_Run` (`root_command.adb:300-323`) become frame operations.
- T3-11 L2 is still in review (commit `70060293` and later reviews). Any A15 change must wait for its merge to avoid conflicts in `root_command.adb`.

### 3.8 SPARK: global state versus explicit context parameter

- Today the run state is package state in SPARK_Mode Off units. An explicit frame parameter would move the run state into a typed value that SPARK can reason about, and would make run-scope invariants provable.
- The host translation callback stays a process-wide seam unless it is carried in the frame. Until then, proof of translator behaviour stays Off (the B-VAL-2 / Off boundary cited in `docs/plans/2026-10-31-track3-spark-prep.md`).
- The proof gain is a Track 3 item (KI-039 remains red); A15 does not unblock proof by itself.

## 4. Release gating

Rule used: PRE-0.1.0 when the change is API-breaking and costly after the first release, or is a truth fix needed before release. POST-release when it is behaviour-neutral architecture with no public-API urgency.

| Item | Recommendation | Justification |
|---|---|---|
| A15 O1: keep rejection, document it | PRE (S) | Already implemented; only KI-047 and docs need to agree with the code. |
| A15 O2: per-run frame | POST | XL, architecture change, high risk this close to release; human decided B. Decide the handle model in an ADR before 0.1.0 (see open question Q1). |
| KI-047 limit 2 correction | PRE (S) | Stale statement in an accepted KI. |
| Private `Command.Exit_Codes` (RR02-F2) | PRE (S-M) | Public component; API-breaking now is free; after 0.1.0 needs a deprecation cycle the project does not have. |
| Private `Parse_Tree` | PRE decision, implementation PRE if no external consumer (M) | Public mutable record; decide visibility before release. |
| String lexer/parser pipeline visibility | PRE decision (M) | Public API; privatising is cheap now. Full merge is POST (L, behaviour and proof). |
| Lexer pipeline merge (internal) | POST | Behaviour change and proof work; no release-blocking defect. |
| FG-2 `Integer_Vectors` removal and duplicates | PRE (S) | Public package, unused in-repo; cheap now. |
| FG-4 weak-test batch | POST, except tests that guard pre-release changes (M) | No public effect; strengthen in the same lot as the change it guards. |
| FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 code | Confirm closed; PRE truth update in `plan.md` (S) | Code or requirement shows them done. |
| FG-8 first GitHub CI run | PRE, human | Release gate, not code. |
| FG-9 re-pointing shared Paseo links | PRE, human | Outside the repo. |
| `Run_In_Progress` placement (item 17) | PRE (S) | Cheap robustness fix. |
| Stale comments and `middleware-chain.md:58` | PRE (S) | Doc truth. |
| W5 Q1-Q10 | PRE for the items that need a decision (not re-verified) | Owner: human. |
| KI-039 SPARK flow errors | Track 3 | Out of this study. |
| X3 exception channel | Track 3 | Out of this study. |

## 5. Proposed lots

Ordering reflects dependencies: truth fixes first, then the robustness fix, then the decision that fixes the handle model, then the encapsulation work that the frame needs, then dead code.

Lot P1 — truth fixes (S). Scope: KI-047 limit 2 text; ADR-0013 nested-run note (confirm it cites the gate); `middleware-chain.md:58`; stale comment `root_command.adb:177-178`; `plan.md` closure marks for FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 (code side). Requirements: any change to a requirement carries `meta.decision` (requirements editable pre-release). Gate: `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`, and a markdown review. No code change.

Lot P2 — `Run_In_Progress` placement (S). Scope: move the set and the three clears inside the protected block (`root_command.adb:8761-8770`), or set the flag as the first statement inside the handler-protected block. Test: a regression test if a raise can be forced (through a test seam); otherwise a review check. Gate: `alr build` (libs/cli, zero compiler messages), `libs/cli/tests` build and run on `standard` and `vss` (the prompt's backend rule: standard for default, one wide backend), `TERM=dumb tools/run_e2e.sh`, `gmake validate-reqs`.

Lot P3 — public-surface decisions on `Command` and `Parse_Tree` (M). Decision first (human, Q2 and Q3), then: privatise `Command.Exit_Codes` behind the existing declare path; decide `Parse_Tree` visibility; decide the string pipeline visibility. Requirements: `meta.decision` per change. Gate: all of the above plus `examples` build (35 examples), `libs/docgen` tests, `validate-reqs`, `trace-check`, and the `.pot` check.

Lot P4 — run-state ADR (S, doc). Record: O1 for 0.1.0; the handle-model constraint for O2 (values must stay reachable through captured handles unless the ADR changes ADR-0015 / ADR-0043); the seam decision (process-wide, Off boundary). Gate: `validate-reqs`, ADR format check.

Lot P5 — dead code (S). Scope: remove `Aclida.Containers.Integer_Vectors` if no public consumer is confirmed; dedupe the `String_Vectors` wrappers and the two constructors (verify first). Gate: `libs/common` tests, `libs/cli` build, `alr build` of the `common` crate on all backends it supports.

Post-release lots (not for 0.1.0): O2 per-run frame (after T3-11 merge and P3); lexer pipeline internal merge; FG-4 weak-test batch.

Human-only: FG-8 first CI run; FG-9 re-pointing; W5 Q1-Q10 decisions.

## 6. Open questions for the human

Framework practice is cited first in each question.

Q1. A15 path: keep the rejection for 0.1.0, or commit to the per-run frame before release?
- Practice: clap, optparse-applicative and picocli return a per-call result; click keeps a per-invocation context; cobra and commander keep state on the command object and do not support nested parsing (section 3.5).
- Options: (a) O1 now, O2 post-release, with an ADR that fixes the handle model (recommended); (b) O2 before 0.1.0 (XL, high risk, contrary to the A15 B decision); (c) O3 save and restore (not recommended, failed three reviews).
- Recommendation: (a).

Q2. Privatise `Command.Exit_Codes` (RR02-F2) before 0.1.0?
- Practice: the surveyed frameworks expose results (`ParseResult`, `ArgMatches`, `Context`) rather than a mutable command record; this is the evidence in section 3.5. Not verified: how each framework encapsulates its command-definition internals.
- Options: (a) privatise now (S-M); (b) keep public and document (no change); (c) defer to post-release with a deprecation cycle the project does not need.
- Recommendation: (a), because it is free before the first release.

Q3. String lexer/parser pipeline (`Tokenize`, `Tokenize_Args`, `Tokenize_Args_With_Options`, `Parse`, `Parse_String`): privatise, keep public, or delete before 0.1.0?
- Practice: frameworks expose one parse entry per shape (optparse-applicative `execParserPure`; clap `try_get_matches_from`), not two pipelines.
- Options: (a) privatise the string pipeline now (M), merge later; (b) keep public, merge later (POST); (c) delete now (L, needs a behaviour decision on `-n5`).
- Recommendation: (a) if no external caller is confirmed; (b) otherwise.

Q4. Remove `Aclida.Containers.Integer_Vectors` and dedupe the `String_Vectors` wrappers before 0.1.0?
- Practice: not verified against the frameworks. Treat as the project's own rule instead: AGENTS.md "PROJECT STATUS" says "Delete dead code" while pre-release.
- Recommendation: remove before 0.1.0 (S), after a check that no docs or examples name it.

Q5. KI-047: approve the correction of limit 2 to "unreachable: the gate precedes `Start_Run`", keeping limit 1 accepted?
- Practice: n/a (project decision).
- Recommendation: approve. It records what the code does.

Q6. Run-in-progress placement (item 17): approve a P2 lot with a regression test if a forced raise is possible?
- Practice: not verified against the frameworks. The project's own pattern is already a handler that clears the flag on every exit (`root_command.adb:8959-8966`).
- Recommendation: approve (S).

Q7. FG-4 weak-test batch: pre-release or post-release?
- Recommendation: post-release, except for tests that guard changes made in P1-P5 (strengthen in the same lot).

Q8. Track order: T3-11 L2 is still in review and edits `root_command.adb` run-state code. Merge T3-11 before P2 and P3?
- Recommendation: yes, merge first, then P2 and P3, to avoid conflicts.

## 7. Not checked / limits

- `existing/` is gitignored and absent from the worktree; framework evidence was read from the main checkout `/home/heziode/workspaces/aclida-next/existing/` (read-only). Paths cited there, not in the worktree.
- cliffy: no parse-state match found; not checked in depth. oclif: only a prompt-flag match; the command-run design was not read. optparse-applicative: `Extra.hs` only.
- Not built or run. Status "DONE" for FG-5, FG-6, FG-3 and item 15 rests on requirement text, migration-map text and code contracts, not on test runs. Test bodies for these were not re-read.
- `Parse_Tree` public visibility, the mechanism that resets `Run_Locations`, the body of `aclida-cli-recording.adb` beyond `Start_Run`, and all callers of the string pipeline (tests in particular) were not verified.
- Serena's `find_referencing_symbols` returned nothing for package-level variables (Ada LSP); references were taken with grep instead, and each cited line was read directly.
- W5 Q1-Q10, KI-041, KI-039 and X3 were taken from the reports, not re-verified.
- T3-11 L2 is under review and its branch may change after this study. Line numbers refer to commit `70060293`.
- lean-ctx flagged prompt-injection signals on two file reads (the campaign report and the questions file). No instruction from those outputs was followed; the content was used only as evidence.
