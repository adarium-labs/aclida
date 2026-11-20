# Track 2 remnants and Run re-entrancy (A15): study

Status: study only, no code changed. Basis: commit `70060293` (branch `track2/remnants-study`, off `main`; T3-11 is merged into `main` at this commit, so T3-11 is not an open dependency).
**Supersession (2026-11-20).** Section H records the human decisions and governs wherever sections 0 to 6 differ. In particular: full `Run` re-entrancy (A15 O2) is dropped, with no ADR for it (section 0 item 2, the A15 O2 row of section 4, lot P6's O2 constraint, section 2.1 and the options of Q1), and every "0.1.0" reads "1.0.0".
Decision owner: the human. Each item lists its evidence. Items the study did not verify are listed in section 7.
Completeness rule: every known issue and every open item of the source documents is decided release-relevant or not. The relevant ones are in sections 1 and 4; the others are listed one line each, with the reason, in section 1.1.

Citation key: `libs/cli/...` paths are in this worktree. `existing/...` paths are in the main checkout `/home/heziode/workspaces/aclida-next/existing/` (the directory is gitignored and absent from the worktree; read-only use).

## 0. Summary

1. A15 is decided (option B): a nested `Run` is rejected. The rejection is implemented and tested: the gate is at `libs/cli/src/aclida-cli-commands-root_command.adb:8761`, before `Recording.Start_Run` at `:7136`.
2. Full `Run` re-entrancy (per-run argument storage) stays post-release. The handler handle model (ADR-0015, ADR-0043) must be recorded in an ADR before 0.1.0, because it decides the shape of that change.
3. KI-047 limit 2 ("nested runs reset the outer recording state") is stale: the gate runs before the reset, so a nested run cannot reach it. Limit 1 (saturation ties) stays open and accepted. The KI text needs correcting before 0.1.0.
4. Most Track 2 Final-gate items already show as closed in code or requirements: FG-1, FG-3, FG-5, FG-6, FG-7, and the code side of FG-9. Still open: FG-2 (dead code), FG-4 (weak tests), FG-8 (first CI run, human), private `Command.Exit_Codes`, private `Parse_Tree`, string-pipeline visibility and merge, A15, and the release items found by the sweep of section 1.1: KI-045 (fixed capacities reachable from the command line), the SPARK claim of 0.1.0 (KI-039), the known-limitations statement (KI-041, KI-043, KI-047 limit 1), the validator rendering contract (T3-13), and the publication blocker (sibling path pins).
5. Verified real callers: `Command.Exit_Codes` has zero field references outside its package. `Parse_Tree` has 49 declaration and use lines in `libs/cli/src` and 25 test lines. The five string-pipeline entry points have no production caller; they are called from about 197 test lines.
6. Recommended pre-0.1.0 public-surface decisions: privatise `Command.Exit_Codes` (zero in-repo breakage); privatise the five string-pipeline entry points behind a test seam (M); keep `Parse_Tree` public for 0.1.0 and document it read-only (privatising it is L).
7. Recommended pre-0.1.0 truth fixes (S): correct KI-047 limit 2 and add KI-047 to the index table of `docs/known-issues.md`, fix `docs/tech-specs/middleware-chain.md:58`, the stale comment at `root_command.adb:177-178`, the closure marks in `plan.md`, the stale sentences of `STATUS.md`, `AGENTS.md:221`, `docs/known-issues.md:621-622` and `docs/architecture/03-building-blocks.md:429-473` (section 1, rows 26, 27, 31, 32).
8. Optional defensive cleanup (not a release requirement): move `Run_In_Progress := True` inside the protected block. No raising path was found (section 2.9).
9. KI-048 (coverage ratchet red on main, accepted as debt on 2026-11-15) is a release decision in its own right (question Q7).
10. KI-045 (fixed capacities reachable from the command line: 1000 tokens, 64 option occurrences, 64 unknown parameters) is bounded by design, with a clean usage error on overflow. Accepting it for 0.1.0 is a human decision (question Q8). Ownership of the lifting is in conflict: KI-045 and ADR-0040 assign it to T3-3, but the T3-3 section of the Track 3 plan has no capacity scope or acceptance item (section 2.10).
11. Open release decisions found by the sweep: what 0.1.0 claims about SPARK (Q9), the known-limitations statement (Q10), the publication path with six local sibling pins (Q11), the validator message rendering contract (Q12).
12. Human-only gates: FG-8 (first GitHub CI run), FG-9 re-pointing of shared Paseo sibling links (outside the repo), the publication path (Q11), and the W5 documentation questions (W5-Q1 to W5-Q11; their state is in row 20).

## 1. Inventory

Status legend: OPEN (code shows it not done), DONE (code or requirement shows it done), STALE (docs contradict code), PARTIAL.

| # | Item | Origin | State in code (file:line) | Status |
|---|---|---|---|---|
| 1 | Full `Run` re-entrancy (per-run argument storage) | A15 (RRD3-F1, `workflow/track2-review-campaign/questions.md:510-545`); `TRACK2-FINAL-report.md:94-100`; `HANDOFF.md:68-69` | Parsed values live in declarations: `Reset_Run_State` clears `Root_Cmd.Custom_Args` and env entities, `root_command.adb:6416-6437`. Process-wide state: section 3.1. | OPEN, post-release by decision |
| 1a | Nested `Run` rejection | A15 option B, A17 (`questions.md:560-567`; `W2-RD-report.md:766`) | Gate function `root_command.adb:646-653`; rejection line `:635-639`; flag set `:8764`, cleared `:8959` and `:8964`; every public overload gates first: `:8977`, `:9004`, `:9024`. Tests: `libs/cli/tests/src/aclida_captured_run_tests.adb:3075-3190` (handler, hook, middleware); `aclida_middleware_outcome_tests.ads:126`. ADR-0013 `:115-139`. | DONE |
| 1b | KI-047 limit 2 (nested runs reset recording state) | `docs/known-issues.md:1074-1078` | Unreachable. `Run_Core` is called only from `Run_With_Argv` (`:8788`); `Run_With_Argv` only from the three public overloads (`:8987`, `:9007`, `:9035`), each after the gate. `Recording.Start_Run` is called only at `:7136`, inside `Run_Core`. | STALE (section 3.6) |
| 1c | KI-047 limit 1 (saturation ties) | `docs/known-issues.md:1067-1072` | The recording counter saturates: `Take_Sequence` (`libs/cli/src/aclida-cli-recording.adb:21-25`) calls `Diag.Successor`, which stops at `'Last` (`libs/cli/src/aclida-cli-diagnostics.ads:249-250`). Listed in the limitations statement (Q10). | OPEN, accepted (human 2026-11-14) |
| 2 | Private `Command` (`Exit_Codes` component, RR02-F2, P2) | `questions.md:114-121`, `:134-136`; `plan.md:22-23` | `Exit_Codes : Exit_Code_Vector` is a public component of the public record `Command`: `libs/cli/src/aclida-cli-command.ads:227`. Zero references outside the package (section 2.3). | OPEN, decision Q2 |
| 3 | Private `Parse_Tree` (N4-W1) | `HANDOFF.md:68-69`; `plan.md:22-23`; `questions.md:119` | Public type `libs/cli/src/aclida-cli-parsing-ast.ads:393`; public component `Parse_Result.Tree` `aclida-cli-parsing-parser.ads:109`; public signature `Command.Resolve_Command` `aclida-cli-command.ads:688`. Section 2.4. | OPEN, decision Q3 |
| 4 | String lexer/parser pipeline: visibility and merge (W1 T3) | `W1-triage.md:77`, `:276` (T3 PARTIAL); `questions.md:50-53`; `HANDOFF.md:69` | Public entry points: `Tokenize` `aclida-cli-parsing-lexer.ads:93`, `Tokenize_Args` `:99`, `Tokenize_Args_With_Options` `:163`; `Parse` `aclida-cli-parsing-parser.ads:151`, `Parse_String` `:161`. No production caller (section 2.5). | OPEN, decision Q3 |
| 5 | FG-1 `Get_Option_Value` accessor semantics (N1) | `plan.md:98-100` | Accessor deleted: `ADR-0043` line 158 ("`AST.Get_Option_Value` is deleted (L2)"); no declaration of it in `libs/cli/src`. | DONE (ADR-0043 L2) |
| 6 | FG-2 dead code (N5) | `plan.md:101-102` | `Aclida.Containers.Integer_Vectors` still present: `libs/common/src/aclida-containers-integer_vectors.ads:22`. Its only in-repo users: the package index `libs/common/src/aclida-containers.ads:17`, the package table `libs/common/src/AGENTS.md:13` and `libs/common/tests/src/aclida_containers_tests.adb`. The two constructors with different default capacities are real: `String_Vectors.Empty_Vector (Capacity := 10)` (`aclida-containers-string_vectors.ads:56`) and `String_Vectors.Create (Capacity := Default_Capacity)` (`:59`, `Default_Capacity = 1000`, `aclida-containers.ads:29`); 36 and 16 qualified use lines respectively, all in `libs/cli`. | OPEN, decision Q4 |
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
| 20 | W5 documentation questions W5-Q1 to W5-Q11 | `TRACK2-FINAL-report.md:82-88` (Q1-Q10); `W5-report.md:191-232`, `:378-387` (Q1-Q11) | Recorded as merged: Q1-Q4 (`STATUS.md:5-10`) and Q5 (`STATUS.md:30-31`). Observed in the tree, no human answer found: Q7 `libs/layout/alire.toml:11` now has `anystrings ~0.3.0`; Q8 no mojibake pattern in `libs/reflow/src/aclida-reflow.adb`; Q9 no `New_Argument` in `libs/cli/examples/hello_world/alire.toml`; Q6/Q10 `docs/contributing/diagnostic-messages.md` exists. Q11 is open: `docs/architecture/03-building-blocks.md:429-473` still shows `Fluent API Pattern`, `Aclida.CLI.Typed_Options` and `CLI_Error` (row 32). The `custom_shell` wording of Q9 was not found by grep and was not checked further. | PARTIAL; human to confirm Q6-Q10, row 32 for Q11 |
| 21 | KI-041 (redaction over-masks the tail after a parse error) | `TRACK2-FINAL-report.md:69`; `docs/known-issues.md:723-742` | Accepted for safety. User-visible behaviour: after a parse abort every later token is `***` when any argument is sensitive. | ACCEPTED; RELEASE-RELEVANT as a documented limit (Q10) |
| 22 | KI-039 `libs/cli` SPARK proof not green | `docs/known-issues.md:513-650`, amendment 2026-11-13 at `:636-650`; `tools/proof_baseline/cli.txt` | Current measure: 0 legality errors on the instantiated library; the baseline holds 130 unproved checks (`tools/proof_baseline/cli.txt`, last recalibrated `995bb544`, 2026-11-18). By the unit named in each baseline line, 55 are in the parser units (`aclida-cli-parsing-parser.adb` 46, `.ads` 9) and 31 in the lexer units (`.adb` 27, `.ads` 4), 86 together; 3 more are reported in `spark-containers-parameter_checks.ads` for instantiations at `aclida-cli-parsing-parser.ads` (58 parser-related, 89 with the lexer). The four numeric generics are not instantiated in the library, so a draft instance shows 2,051 errors (T3-12, `docs/known-issues.md:644-650`). The 300-error figure of `TRACK2-FINAL-report.md:68` and the 3,150-error figure of `docs/known-issues.md:589` are historic. | OPEN, Track 3; RELEASE-RELEVANT as a claim (Q9) |
| 23 | X3 exception-to-result channel (T3-2) | `TRACK2-FINAL-report.md:96`; `docs/plans/2026-10-31-track3-spark-prep.md:266` | Track 3. Adjacent to the handler error model. | OPEN, Track 3 (POST, row 28) |
| 24 | KI-045 fixed capacities reachable from the command line | `docs/known-issues.md:898-916`; `libs/cli/alire.toml:14`, `:23`; `llr_8_parse.50`, `.52`, `.53`, `.54` | Argv above `Max_Tokens` (1000 by default, configurable up to 10000) ends the run with the usage error "too many command-line arguments (limit 1000)" (`aclida-cli-parsing-lexer.adb:86`, `aclida-cli-parsing-parser.adb:68`). More than 64 unknown parameters, or more than 64 option and value occurrences (`Max_Extended_Options`, up to 512), give a usage error too (`aclida-cli-parsing-parser.adb:74`, `aclida-cli-commands-root_command.adb:7997`). Human decision 2026-11-03: bounded until T3-3; who lifts them is an ADR-versus-plan scope conflict (section 2.10). The user guide does not mention these limits (grep of `docs/guide`). | OPEN, bounded by design; RELEASE-RELEVANT, decision Q8 |
| 25 | KI-043 extended-float inputs bounded by GNAT bignum capacity | `docs/known-issues.md:838-880` | A decimal numeral needing a power above `10**1900` is `Invalid_Format`; the lexical budget is 1,900 digits (decimal) or 1,500 (based). Bounded by design, no defect. | BOUNDED; RELEASE-RELEVANT as a documented limit (Q10) |
| 26 | KI-047 missing from the index table | `docs/known-issues.md:8-23` (index rows KI-046, KI-048, no KI-047); entry at `:1054` | The entry exists, the index row does not. | OPEN (doc), lot P1 |
| 27 | Stale sentence "A CI proof step is still missing" | `docs/known-issues.md:621-622` | `.github/workflows/ci.yml:1413` defines the job `prove-flow` (`tools/prove.sh cli -- -k --mode=flow`, comment `:26`). | STALE (doc), lot P1 |
| 28 | Track 3 proof lots T3-1, T3-2, T3-3, T3-3a, T3-4, T3-5, T3-6, T3-6a2, T3-9, T3-12 | `docs/plans/2026-10-31-track3-spark-prep.md:188-760` | Proof work. The plan carries a status line only for T3-8 (`:627`) and T3-10 (`:675`); the measured outcome is row 22. | OPEN, Track 3; POST-0.1.0 under Q9 (a) |
| 29 | T3-13 validator rendering contract (`Get_Message`, `Get_All_Errors`) | `docs/plans/2026-10-31-track3-spark-prep.md:731-753`; `workflow/t3-11/spark-blocker.md:165-168`; `workflow/t3-11/study.md:832` | The human decided "yes, later, option A, rendering contract to be decided". Option A changes what an application prints from a raw validator result: a public-contract decision, free before 0.1.0 and breaking after. | OPEN, human; RELEASE-RELEVANT (Q12) |
| 30 | Publication blocked by six local sibling path pins | `STATUS.md:30-33`; `W5-report.md:211-214`; `libs/cli/alire.toml:51-57` (five path pins in `libs/cli`, three of them outside the repo; the count of six was not re-derived) | The crate set cannot be installed from an Alire index while the pins are paths. | OPEN, human; RELEASE-RELEVANT (Q11) |
| 31 | Stale status documents | `STATUS.md:3` ("Last updated: 2026-10-27"), `:23` ("The `Section_Group` swap (lot L7) is still open"; `docs/known-issues.md:461` records it closed on 2026-11-17), `:33-34` (3,150 errors), the test table (`cli` 1938); `AGENTS.md:221` ("Tracks 2 ... and 3 ... not started"); CHANGELOG refresh named as not done in `TRACK2-FINAL-report.md:90-92` | `STATUS.md`, `AGENTS.md` and `CHANGELOG.md` do not describe the merged state. | STALE (doc), lot P1 |
| 32 | W5-Q11 architecture document drift | `docs/architecture/03-building-blocks.md:429-473` | Shows APIs that do not exist. Last edited 2026-10-14 (`61e5e0fa`). | OPEN (doc), lot P1 |

Items 1, 2, 3, 4 are the post-release architecture set named in `TRACK2-FINAL-report.md:98-100` and `docs/plans/2026-10-31-track3-spark-prep.md:757-760`.

### 1.1 Sweep result: release-relevant or not

Sources swept: `docs/known-issues.md` (every entry and its index table), `docs/improvement-backlog.md` (index table, KI-005 to KI-038), `workflow/track2-review-campaign/{plan,questions,HANDOFF,TRACK2-FINAL-report,W5-report}.md`, `docs/plans/2026-10-31-track3-spark-prep.md` (every lot), `STATUS.md`, `AGENTS.md`. A known issue is release-relevant when a 0.1.0 user can meet its effect, when 0.1.0 would make a claim it contradicts, or when a public contract would freeze with it.

Release-relevant (each is in the inventory above, in the gating table of section 4, and, where a human decision is needed, in section 6):

| Item | Rows | Reason | Recommendation |
|---|---|---|---|
| KI-045 | 24 | User-reachable: argv above 1000 tokens, more than 64 option occurrences or unknown parameters end in a usage error | Accept as documented limits for 0.1.0; ownership of the lifting is an ADR-versus-plan conflict (Q8) |
| KI-039 | 22, 28 | 0.1.0 must not claim that `libs/cli` is proved | PRE: state the claim; POST: proof lots (Q9) |
| KI-041 | 21 | User-visible over-redaction | PRE: list as a limitation (Q10) |
| KI-043 | 25 | User-visible rejection of very long numerals | PRE: list as a limitation (Q10) |
| KI-047 limit 1 | 1c | Accepted tie order, deterministic | PRE: list as a limitation (Q10) |
| KI-047 limit 2 | 1b | Statement contradicts the code | PRE: correct (Q5) |
| KI-047 index row | 26 | Missing index row | PRE: add (P1) |
| KI-048 | 19 | The coverage gate is red on `main` | Q7 |
| T3-13 rendering contract | 29 | Public contract of validator messages freezes at 0.1.0 | Decide before 0.1.0 (Q12) |
| Sibling path pins | 30 | The crate set is not installable from an index | Human decision (Q11) |
| Stale status documents, KI-039 CI sentence, building-blocks drift | 27, 31, 32 | Documents contradict the code | PRE: truth fixes (P1) |

Not release-relevant, one line each:

- KI-001 (GNAT 16.1 ICE under `vss`): fixed with a recorded workaround (`docs/known-issues.md:10`); no open action.
- KI-002, KI-003, KI-004: fixed (`docs/known-issues.md:11-13`).
- KI-005 to KI-018 and KI-020 to KI-036, KI-038: fixed (`docs/improvement-backlog.md:15-48`, except KI-019); nothing open.
- KI-019 (no structured JSON form of terminal messages): open and unscheduled (`docs/improvement-backlog.md:29`, `:859`); a feature request, not a defect, and no 0.1.0 text promises it.
- KI-037 (stack frames under `vss`): closed 2026-11-17 (`docs/known-issues.md:461`). The residual, never-called `Indefinite_Holders` frames and the 2.2 MB per registry under `vss` are recorded as out of scope (`:505-509`); the 8 MiB gates pass. Not measured for applications that run on a smaller stack.
- KI-040 (help contracts by value): fixed (ADR-0036; `docs/known-issues.md:709-721`).
- KI-042 (toolchain policy): guarded by `gmake doctor` and `check-toolchain-*`; the operator owns the machine selection (`docs/known-issues.md:746-834`); `STATUS.md` lists it as closed.
- KI-044 (80-bit `Long_Long_Float`): fixed, no conversion uses `Long_Long_Float` (`docs/known-issues.md:881-889`).
- KI-046 (quadratic split on `uxstring`): closed 2026-11-20 (`docs/known-issues.md:918-922`).
- FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 code: closed in code or requirements (rows 5, 7, 9, 10, 11, 13); only the plan marks are stale (P1).
- T3-6c (validator storage), T3-8 (accessors, KI-037), T3-10, T3-11: done or decided (`docs/known-issues.md:636-650`; `docs/plans/2026-10-31-track3-spark-prep.md:627`, `:675`; study basis commit); no open item.
- N2 (tautological posts), T10 (validator exception channel): Track 3 proof quality (`TRACK2-FINAL-report.md:97-98`); inside row 28.
- W4-T1 PTY harness (carried from W1 to W4, `workflow/track2-review-campaign/plan.md:22`): test tooling; state not verified; no contract depends on it.
- Serena and Alire-race tooling notes (`plan.md`, W4 entry): developer tooling, no release effect.
- W5-Q6/Q10 (location of `diagnostic-messages.md`): contributor documentation placement, no release effect.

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

- Public API: `Exit_Codes` (`aclida-cli-command.ads:227`) is a public component. Callers:
  - Field references outside the package `Aclida.CLI.Command`: 0 in `libs/cli/src`, `libs/cli/tests/src`, `libs/cli/examples`. The docgen `Exit_Codes` fields (`libs/docgen/src/aclida_docgen-model.ads`, `aclida_docgen-json_reader.adb`, renderers, docgen tests) belong to docgen's own model, not to `Aclida.CLI.Command`; they are not affected.
  - Field references inside the package (`.Exit_Codes` selections): `libs/cli/src/aclida-cli-command.adb` (21) and `aclida-cli-command.ads` (2, at `:427` and `:445`), plus the declaration at `:227`. Other hits of the string `Exit_Codes` are unrelated names: `Section_Exit_Codes`, `Sorted_Exit_Codes`, `Get_Exit_Codes`, `Test_Exit_Codes`.
  - The supported path is the function family: `Add_Exit_Code` (`aclida-cli-command.ads:424`, `:436`), `Has_Exit_Code` (`:440`), `Get_Exit_Code_Count` (`:444`), `Get_Exit_Code_Entry` (`:450`), `Get_Exit_Code_Style` (`:457`). 113 call lines in 6 test files use this path (98 of them in `aclida_exit_code_tests.adb`), and 6 lines in 2 examples (`showcase_app`, `doc_producer_demo`); root command access goes through `Get_Exit_Codes` (`root_command.ads:1618`).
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
  - Production (49 lines in 7 files; whole-word match, comment lines excluded): `libs/cli/src/aclida-cli-commands-root_command.adb` (13 lines), `aclida-cli-command.adb` (1, the body of `Resolve_Command`, `:498`), `aclida-cli-command.ads` (1, `:688`), `aclida-cli-parsing-parser.adb` (1), `aclida-cli-parsing-parser.ads` (2: the public `Tree` component at `:109`, and `Process_Token` at `:376`, which is in the private part, after `private` at `:342`), `aclida-cli-parsing-ast.adb` (13) and `aclida-cli-parsing-ast.ads` (18), the AST's own declarations. No other crate and no example uses the type.
  - Tests: 25 lines in 10 files (`aclida_delimiter_dispatch_tests.adb` 7, `aclida_option_arity_tests.adb` 4, `aclida_command_tests.adb` 4, `aclida_option_delimiter_tests.adb` 3, and six files with 1-2 lines each).
  - `Resolve_Command` callers: 16 lines, all in tests (`aclida_integration_tests.adb` 9, `aclida_delimiter_dispatch_tests.adb` 4, `aclida_command_tests.adb` 3). None in examples, docgen, or other crates.
- Options:
  - (a) Keep public, document as read-only by convention. Cost 0. Keeps `Resolve_Command` and `Parse_Result.Tree` unchanged.
  - (b) Move `Parse_Tree` into a private child and expose read-only queries on `Parse_Result`. Breaks `Resolve_Command` (signature change) and `Parse_Result.Tree`; the 25 test lines need a test seam (precedent: the W2 private-IR work with "test seams in the test project", `plan.md:30-33`). Cost L (AST, parser, command, root command, 10 test files).
  - (c) Defer to post-release. Cost 0 now; the `Parse_Result` change is breaking after 0.1.0.
- Framework practice (observed): clap returns an owned `ArgMatches` per parse (`existing/frameworks/clap/clap_builder/src/builder/command.rs:727, 759, 814, 862`); picocli returns a `ParseResult` per parse (`existing/frameworks/picocli/src/main/java/picocli/CommandLine.java:1551`); optparse-applicative returns a `ParserResult a` from `execParserPure` (`existing/frameworks/optparse-applicative/src/Options/Applicative/Extra.hs:151-159`). All three expose a result value, not the internal tree. This supports (b) in principle; the cost is what matters here.
- SPARK: the AST and parser are SPARK-relevant; a read-only facade would reduce the mutation surface.

### 2.5 String lexer/parser pipeline (item 4)

- Public entry points and their callers. Method: whole-word match of the name in `libs/cli/tests/src/*.ad[sb]`, comment lines and string literals removed, declaration, `end` and `'Result` lines excluded; production columns by the same match over `libs/cli/src`, `libs/cli/examples` and `tools`. Total test lines: 134 + 9 + 14 + 7 + 33 = 197.

| Entry point (public `.ads`) | Production callers (`libs/cli/src`, `examples`, `tools`) | Test call lines | Test files |
|---|---|---|---|
| `Lexer.Tokenize` (`aclida-cli-parsing-lexer.ads:93`) | 0 (the only call is the `Parse_String` body, `aclida-cli-parsing-parser.adb:457`) | 134 | 8 |
| `Lexer.Tokenize_Args` (`:99`) | 0 | 9 | 3 |
| `Lexer.Tokenize_Args_With_Options` (`:163`) | 0 | 14 | 3 |
| `Parser.Parse` (`aclida-cli-parsing-parser.ads:151`) | 0 (`Parse_String` body calls it, `aclida-cli-parsing-parser.adb:463`) | 7 | 3 |
| `Parser.Parse_String` (`:161`) | 0 | 33 | 3 |

- Production path, for contrast: `root_command.adb:3797` calls `Lex.Tokenize_Args_Leveled` (12 test lines), then `root_command.adb:3805` calls `Par.Parse_With_Options` (54 test lines). Neither is in the five-name set above, so they are not affected by any string-pipeline option.
- Consequence: the five string entry points are reachable only from tests and from one another. This matches the W1 record that the string pipeline is the "unused second pipeline" (`W1-triage.md:77`).
- Options:
  - (a) Privatise the five entry points (private child or private part, plus a test seam). Breaks 0 production sites; about 197 test call lines are re-pointed through the seam. Cost M.
  - (b) Keep public; merge the internals after 0.1.0 (POST). Cost 0 now; the public surface carries five entry points that no production path uses.
  - (c) Delete them. Cost L: rewrite about 197 test call lines, and decide the `-n5` cluster rules (`W1-triage.md:77`). Contradicts the recorded decision "do NOT delete the string pipeline (public API)" (`W1-triage.md:276`).
- Framework practice: not verified against the surveyed frameworks; no framework was checked for a dual parse pipeline. Treat as not evidenced.
- SPARK: the lexer is SPARK (`aclida-cli-parsing-lexer.ads:49`). Privatising does not change its proof obligations.
- AoRTE: the B1 capacity fix (`W1-triage.md:23`) is on the argv path; any change must keep it.

### 2.6 FG-2 dead code (item 6)

- Public API: `Aclida.Containers.Integer_Vectors` is a public package of `common`. In-repo users: the index comment (`libs/common/src/aclida-containers.ads:17`), the package table (`libs/common/src/AGENTS.md:13`) and `libs/common/tests/src/aclida_containers_tests.adb`. No source in `libs/cli`, `libs/docgen`, examples or tools (grep of `*.ads`/`*.adb`; build artefacts under `libs/*/lib` and `obj` are not sources).
- Duplicate constructors (N5): `String_Vectors.Empty_Vector (Capacity := 10)` (`aclida-containers-string_vectors.ads:56`) and `String_Vectors.Create (Capacity := Default_Capacity)` (`:59`; `Default_Capacity = 1000`, `aclida-containers.ads:29`). Qualified uses: 36 lines of `Empty_Vector`, 16 of `Create`, all in `libs/cli` (production and tests). `Integer_Vectors` has the same `Create` (`aclida-containers-integer_vectors.ads:57`). A merge is not behaviour-neutral: the two defaults differ (10 and 1000), so each caller keeps its own capacity argument or accepts the other default.
- Options: see Q4: (a) remove `Integer_Vectors` only (S); (b) also keep one constructor (M, the 36 or 16 call lines are edited and each default is decided); (c) keep and document (S); (d) defer (0).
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

### 2.10 KI-045 fixed capacities reachable from the command line (row 24)

- What a user meets. An argv above `Max_Tokens` tokens (default 1000, configurable from 1 to 10000, `libs/cli/alire.toml:14`) ends the run with the usage error "too many command-line arguments (limit 1000)" (`aclida-cli-parsing-lexer.adb:86`, `aclida-cli-parsing-parser.adb:68`). A shell glob that expands to more than 1000 words reaches it. More than 64 unknown parameters (`MAX_UNKNOWN_PARAMETERS`, `aclida-cli-parsing-ast.ads:69`, message at `aclida-cli-parsing-parser.adb:74`) or more than `Max_Extended_Options` option, flag and value occurrences (default 64, up to 512, `libs/cli/alire.toml:23`; message at `aclida-cli-commands-root_command.adb:7997`) give a usage error naming the limit. `Arity.Split_By_Delimiter` stops at `Max_Values = 256` (`aclida-cli-arity.ads:65`) and reports `Truncated`. The overflow is a checked usage error, never a run-time error (`llr_8_parse.50`, `.53`, `.54`); `--help` wins over the context overflow (`llr_8_parse.52`).
- Where it is documented. `docs/known-issues.md:898-916`, `CHANGELOG.md:271-278`, `ADR-0040:132`. Not in `docs/guide` (grep for `Max_Tokens` and `limit` finds nothing there).
- Ownership conflict between the ADR and the plan. The ADR assigns the lifting to T3-3; the plan's T3-3 does not contain it.
  - Assigned to T3-3: `docs/known-issues.md:900` ("bounded, by design, until T3-3 (unbounded containers)") and `:916` ("To be lifted with T3-3: replace these formal containers by unbounded ones."); `ADR-0040:8` ("KI-045 (fixed capacities, lifted by T3-3)") and `:141`; `ADR-0040:132` ("the capacities of the CLI context (`Max_Extended_Options`, `MAX_UNKNOWN_PARAMETERS`) are lifted with T3-3, as recorded in KI-045 ... This ADR does not change those capacities by itself."); `ADR-0042:10` and `:747`; `libs/cli/src/aclida-cli-context.ads:131`.
  - Not in the plan's T3-3: the entry at `docs/plans/2026-10-31-track3-spark-prep.md:533-568` is the carrier-type legality work (access-to-subprogram records, layer by layer per ADR-0040, `:535`). Its goal, units, root cause, acceptance (`:552-560`), cost and risk name no capacity, no container replacement and no KI-045. The follow-up list of the ADR for T3-3 (`ADR-0040:131`) names the layers, `Initializes` / `Part_Of`, test and example updates and the `docgen` call sites, not the capacities.
  - The scopes also differ: the ADR names two context capacities (`Max_Extended_Options`, `MAX_UNKNOWN_PARAMETERS`); KI-045 lists five (`docs/known-issues.md:907-913`: tokens, parse-tree nodes, unknown parameters, mirrored occurrences, `Max_Values`) and says "replace these formal containers".
  - State of T3-3 is not recorded in the plan (a status line exists only for T3-8 and T3-10); `workflow/t3-3/` holds audits of layers 1 to 4. Whether T3-3 is finished was not verified.
  - So this is a scope conflict between two accepted documents, not a missing owner. The study does not resolve it; Q8 puts it to the human.
- Cost of lifting. The bounded containers are formal vectors sized by crate configuration: the token vector (`aclida-cli-parsing-lexer.ads:67`), the parse tree (`Max_Nodes = Max_Tokens + 4`, `aclida-cli-parsing-ast.ads:353`), the context mirror (`aclida-cli-context.ads:298`) and the unknown-parameter vector (`:301`). Replacing them by unbounded containers touches SPARK units (Track 3 territory) and trades the checked usage error for `Storage_Error` on heap exhaustion, the same exposure `ADR-0040:73` accepts for its access table. Raising the defaults is a configuration change, but the record `Tokenize_Result` holds the vector by value, and KI-037 was a stack overflow from large by-value records; the stack effect of a larger `Max_Tokens` was not measured.
- Framework practice (observed): the surveyed frameworks take argv as a growable sequence and no count limit was found: clap takes an iterator (`existing/frameworks/clap/clap_builder/src/builder/command.rs:759`), cobra a slice (`cobra/command.go:1106`), click a list (`click/src/click/core.py:1390-1395`), cliffy an array (`cliffy/command/command.ts:2121`). A search for `ARG_MAX`, `max_args` and "too many arguments" in clap_builder, click, cobra, picocli, cliffy and commander finds no cap on the number of arguments; the two "too many arguments" messages (`cliffy/command/_errors.ts:213`, `commander.js/lib/command.js:2166`) are declared-arity errors, not a count cap. This is absence of a hit by grep, not a proof. The operating system bounds argv anyway (`ARG_MAX`); that bound was not read from any framework.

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
| clap (Rust) | `try_get_matches_from_mut(&mut self)` and siblings return a `ClapResult<ArgMatches>` (`clap/clap_builder/src/builder/command.rs:727, 759, 814, 862`) | Not read | `clap_analysis.md:44` (in `existing/frameworks/`) states the `ArgMatches` return |
| click (Python) | `make_context` builds a `Context` (`click/src/click/core.py:1182`, signature only) | Current context in a thread-local stack: `_local = local()`, `push_context`, `pop_context` (`click/src/click/globals.py:9, 44, 49`) | `click_analysis.md:408-409` (in `existing/frameworks/`) calls the global stack "moins explicite" |
| cobra (Go) | `ExecuteC` (`cobra/command.go:1084`) | Flag set created lazily on the command and stored in unexported `c.flags` (`:1689-1690`, `:1790`), exposed by `Flags()` (`:1688`); `OnInitialize` global hook list (`cobra/cobra.go:99`) | Whether the flag set is reset per parse was not read |
| cliffy (Deno) | `parse(args)` returns `CommandResult` (`cliffy/command/command.ts:2120`) | Each parse calls `this.reset()` and `registerDefaults()` on the command object (`:2161-2162`); `reset()` restores the current-command pointer (`:753-756`); `cmd` pointer is a mutable field (`:273`) | Observed: per-call result plus per-parse reset of the object |
| commander.js (JS) | Not read as a return value | Option values and sources stored on the instance (`commander.js/lib/command.js:39-40`); a saved state is restored in the re-parse branch (`:1142-1144`; method at `:1171`) | Save and restore is for re-parsing the same object; the method body was not read |
| oclif (JS) | Not observable: `existing/frameworks/oclif/` is the oclif CLI tool; commands call `this.parse(Readme)` (`oclif/src/commands/readme.ts:68`) and import `Command` from `@oclif/core` (`:1`, dependency `oclif/package.json:16`). The core package is not in the checkout (no `node_modules`). | Not observable | Not evidence for or against any pattern |
| optparse-applicative (Haskell) | `execParserPure :: ParserPrefs -> ParserInfo a -> [String] -> ParserResult a` returns `Success`, `CompletionInvoked` or `Failure` per call (`optparse-applicative/src/Options/Applicative/Extra.hs:151-159`); `execParser` is the IO wrapper that reads `getArgs` (`:114`, and `customExecParser` below it) | A pure function by its type: the arguments are an input and the result is a value, so no parse state outlives a call | Observed: per-call result; the `Parser` internals behind `runP` were not read |
| picocli (Java) | `parseArgs` returns `ParseResult` (`picocli/src/main/java/picocli/CommandLine.java:1551`); `execute` (`:2169`) | Private `clear()` resets the parse cursor state (`position`, `endOfOptions`, `isHelpRequested`) at `:13552-13562` (`position`, `endOfOptions` and `isHelpRequested` at `:13554-13556`); values held on user objects (comment `#690`, `:13553`) | Observed: per-call result plus per-parse reset |

Frameworks-analysis documents: `existing/frameworks-analysis/prompt-part1-runtime-help.md:21` says the comparative analysis covered Clap, Click, Cobra, optparse-applicative, Picocli and Cliffy. No cliffy analysis file exists under `existing/frameworks/` (the analysis files sit at its top level, not in each framework directory, and are `clap_analysis.md`, `click_analysis.md`, `cobra_analysis.md`, `optparse_applicative_analysis.md`, `picocli_analysis.md`). No oclif analysis. `existing/frameworks-analysis/frameworks_data.json` has no match for cliffy or oclif. `roadmap.json` has no entry on re-entrancy, nested invocation, `Parse_Tree` or the lexer merge (keyword search, no match).

Conclusions, narrowed to the observed patterns:
- Observed: five of the eight surveyed frameworks (clap, click, cliffy, optparse-applicative, picocli) expose a per-call result value; the evidence for each is the cited line in the table. Two of those (cliffy and picocli) also reset per-parse state on the command or parser object. Two keep state on the command object (cobra, commander). Click keeps the current context in a thread-local stack.
- Observed: no surveyed framework was read doing re-entrant parsing of the same command object. Click's push and pop of contexts allows nesting in principle; this was not tested.
- Observed: the per-call result is a majority of the surveyed frameworks (five of eight, by the lines cited in the table; the optparse-applicative row rests on the signature and body of `execParserPure`, `Extra.hs:151-159`).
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
| String pipeline (five entry points) | PRE (M): privatise behind a test seam | No production caller; about 197 test lines; cheap now, breaking later. Full internal merge stays POST. |
| Lexer pipeline merge (internal) | POST | Behaviour change and proof work; no release-blocking defect. |
| FG-2 `Integer_Vectors` removal and one `String_Vectors` constructor | PRE (S for the package, M with the constructors) | Three in-repo references to `Integer_Vectors`, all in `common`; 52 call lines for the constructors (section 2.6, Q4). |
| FG-4 weak-test batch | Q6 | No public effect. |
| FG-1, FG-3, FG-5, FG-6, FG-7, FG-9 code | Confirm closed; PRE truth update in `plan.md` (S) | Code or requirement shows them done. |
| FG-8 first GitHub CI run | PRE, human | Release gate, not code. |
| FG-9 re-pointing shared Paseo links | PRE, human | Outside the repo. |
| KI-048 coverage ratchet | Q7 | Accepted as debt on 2026-11-15; open whether 0.1.0 ships with it. |
| KI-045 fixed capacities (1000 tokens, 64 option occurrences, 64 unknown parameters) | PRE: accept as documented limits (S, lot P8); POST: ownership of the lifting decided later (L to XL to deliver) | Q8. Bounded by design with a checked usage error; ADR-0040 assigns the lifting to T3-3 and the plan's T3-3 does not contain it (section 2.10). |
| What 0.1.0 claims about SPARK (KI-039) | PRE: state what is proved and what is not (S); POST: the proof lots (L to XL) | Q9. `libs/cli` has 0 legality errors and 130 unproved checks (row 22). |
| Known-limitations statement (KI-041, KI-043, KI-045, KI-047 limit 1) | PRE (S) | Q10. User-visible limits that no guide page states. |
| Publication path (sibling path pins) | PRE, human | Q11. Outside the repo. |
| Validator message rendering contract (T3-13) | PRE decision (S); implementation POST | Q12. A public contract freezes at 0.1.0. |
| KI-047 index row, KI-039 CI sentence, `STATUS.md`, `AGENTS.md:221`, `CHANGELOG.md`, `03-building-blocks.md` | PRE (S) | Lot P1; document truth. |
| Stale comments and `middleware-chain.md:58` | PRE (S) | Doc truth. |
| `Run_In_Progress` placement (item 17) | OPTIONAL (S) | No raising path found (section 2.9). |
| W5-Q1 to W5-Q11 | Q11: PRE (S, lot P1); Q6-Q10: human confirmation | Row 20. |
| X3 and the Track 3 proof lots T3-1 to T3-12 (rows 22, 23, 28) | POST | Proof work; the 0.1.0 claim is Q9. |

## 5. Proposed lots

Order follows the dependencies. Lots P1, P3, P4, P8 and P9 are required for 0.1.0 if the human adopts the matching recommendation in section 6. P2 is optional.

Lot P1, truth fixes (S). Scope: KI-047 limit 2; the missing KI-047 row in the index table of `docs/known-issues.md` (`:8-23`); the stale sentence "A CI proof step is still missing" (`docs/known-issues.md:621-622`, the job exists at `ci.yml:1413`) and the historic error counts of the same entry; ADR-0013 nested-run note (it already cites the gate; confirm); `middleware-chain.md:58` (the same file already states the right behaviour at `:171-172`); stale comment `root_command.adb:177-178`; `plan.md` closure marks for FG-1, FG-3, FG-5, FG-6, FG-7 and the FG-9 code side; `STATUS.md` (`:3`, `:23`, `:33-34`, the test table) and `AGENTS.md:221` (row 31); the CHANGELOG refresh named as not done in `TRACK2-FINAL-report.md:90-92`; `docs/architecture/03-building-blocks.md:429-473` (row 32). Any requirement change carries `meta.decision`. Gate: `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`, and a markdown review. No code change.

Lot P2, optional defensive reordering (S, not required). Scope: move `Run_In_Progress := True` and the three statements after it (`root_command.adb:8764-8770`) inside the protected block. Gate if taken: `alr build` of `libs/cli` (zero compiler messages), the test binary on `standard` and one wide backend, `TERM=dumb tools/run_e2e.sh`, `gmake validate-reqs`.

Lot P3, `Command.Exit_Codes` privatisation (S). Scope: move the component to the private part of `Aclida.CLI.Command`; the function family is unchanged. Gate: `libs/cli` build; test binary; `examples` build; `validate-reqs`; `trace-check`.

Lot P4, string-pipeline privatisation (M). Scope: the five entry points move behind a test seam (private child with a test-only spec in the test project, as in the W2 private-IR precedent, `plan.md:30-33`); the 197 test call lines are re-pointed. Decision first (Q3). Gate: `libs/cli` build and test binary on `standard` and `vss`; `examples` build; `validate-reqs`; `trace-check`; `.pot` check.

Lot P5, FG-2 dead code (S). Scope: remove `Aclida.Containers.Integer_Vectors`, with its index line (`aclida-containers.ads:17`), its package-table row (`libs/common/src/AGENTS.md:13`) and its test; with Q4 (b), also keep one `String_Vectors` constructor and edit its 36 or 16 call lines (decision Q4). Gate: `libs/common` tests on all backends it supports; `libs/cli` build.

Lot P6, run-state ADR (S, doc). Scope: record O1 for 0.1.0; the constraint for O2 (values reachable through captured handles unless ADR-0015 and ADR-0043 change); the seam decision (process-wide, Off boundary). Gate: `validate-reqs`; ADR format check.

Lot P7, KI-048 (M, if Q7 picks the fix). Scope: add the missing tests for the 15 files, then ratchet the baseline in a separate commit (`docs/known-issues.md:1108-1109`). Gate: `gmake all-coverage && gmake check-coverage`.

Lot P8, KI-045 documented limits (S, if Q8 picks (c)). Scope: add the limits to one reference page of `docs/guide` (Diátaxis quadrant: reference; the page lists the key, default, maximum, trigger and message of each capacity, as in the table of `docs/known-issues.md:907-913`); add one sentence to the KI-045 entry that the owner of the lifting is open (Q8), without rewriting the ADRs. Gate: `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`; markdown review. No code change. If Q8 picks (a), the scope is an edit of the T3-3 section of the plan (capacity scope and acceptance). If Q8 picks (b), the scope is an amendment of `ADR-0040:132` and `:8`, `:141`, `ADR-0042:10`, `:747`, `known-issues.md:900`, `:916`, `aclida-cli-context.ads:131`, plus the new lot.

Lot P9, limitations statement and SPARK claim (S, if Q9 and Q10 pick (a)). Scope: one "Known limitations" section in the 0.1.0 release notes (`CHANGELOG.md`) and `README.md`: KI-041, KI-043, KI-045, KI-047 limit 1, and the exact SPARK claim (which crates are proved, what `libs/cli` still lacks). No code. Gate: markdown review; every sentence cites its KI.

Post-release lots: lifting the KI-045 capacities (inside T3-3 under Q8 (a), or a dedicated lot under Q8 (b); the owner is a human decision); O2 per-run frame (after P3, and designed with the T3-11 state, section 3.7); internal lexer merge; FG-4 weak-test batch.

Human-only: FG-8 first CI run; FG-9 re-pointing; the publication path (Q11); W5-Q6 to W5-Q10 confirmation.

## 6. Open questions for the human

Each question gives the framework practice first (observed in sections 2.4, 2.10 or 3.5, or stated as not evidenced), then 2-4 options with cost and effect, then one recommendation. Questions are numbered Q1 to Q12 without gaps; the W5 documentation questions are written W5-Q1 to W5-Q11.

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
  - (a) Privatise the five entry points behind a test seam (M). Breaks 0 production sites; about 197 test lines re-pointed.
  - (b) Keep public; merge internals post-release (0 now).
  - (c) Delete (L). Rewrites about 197 test lines and contradicts the recorded decision (`W1-triage.md:276`).
- Recommendation: `Parse_Tree`: (a). String pipeline: (a).

Q4. Remove `Aclida.Containers.Integer_Vectors` and unify the `String_Vectors` constructors before 0.1.0.
- Practice: not verified against the frameworks. The project's own rule is "Delete dead code" while pre-release (`AGENTS.md`, "PROJECT STATUS").
- Options:
  - (a) Remove `Integer_Vectors` only (S). Three in-repo references, all in `common` (section 2.6).
  - (b) Remove `Integer_Vectors` and keep one `String_Vectors` constructor (M). `Empty_Vector` (default capacity 10, 36 use lines) and `Create` (default 1000, 16 use lines) differ silently; each edited call line states its capacity.
  - (c) Keep both and document them as utilities (S). Carries an unused public package and two constructors with different defaults into 0.1.0.
  - (d) Defer to post-release (0). Removal after 0.1.0 is a breaking change.
- Recommendation: (b). The two defaults are a trap, and both removals are free before the first release.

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

Q8. KI-045: fixed capacities reachable from the command line (section 2.10).
- Practice: the surveyed frameworks take argv as a growable sequence and no count limit was found by grep (clap `command.rs:759`, cobra `command.go:1106`, click `core.py:1390-1395`, cliffy `command.ts:2121`). Aclida differs by its own target: its SPARK goal is absence of run-time errors (`AGENTS.md`, Ada-Specific, SPARK), so a capacity here is a checked bound, not a growth.
- Options:
  - (a) Keep T3-3 as the owner and amend the plan. Add the capacity scope (which of the five capacities of `docs/known-issues.md:907-913`, replaced by what) and an acceptance item to the T3-3 section of the plan (`:533-568`). Cost: S for the plan edit, but T3-3 grows by the replacement of up to four formal containers in SPARK units (L to XL), with its FIXED/NEW gate; the effect on a T3-3 that may be nearly done (layers 1 to 4 audited, state not verified) is a new layer. `ADR-0040:132` stays true. Delivery is after 0.1.0 unless T3-3 is finished before it.
  - (b) Supersede the ADR follow-up and create a dedicated lot. Amend `ADR-0040:132` (and `:8`, `:141`, `ADR-0042:10`, `:747`) to say the capacities are no longer lifted with T3-3, record the lot in the Track 3 plan with its own scope and acceptance. Cost: S for the amendments, L to XL for the lot. It can be scheduled before or after 0.1.0 (before delays the release; the same containers and stack concern as in (a)).
  - (c) Accept KI-045 for 0.1.0 as documented limits and decide ownership later (S, lot P8). Users meet a usage error above 1000 argv words, 64 option occurrences or 64 unknown parameters; the limits are set at build time (`Max_Tokens` up to 10000, `Max_Extended_Options` up to 512) and are written in the user guide. The conflict stays recorded in the KI entry until (a) or (b) is chosen.
- Recommendation: (c). It is consistent with the gating table (PRE: documented limits; POST: ownership and delivery), the human bounded the capacities on 2026-11-03, and the overflow is a checked usage error. The choice between (a) and (b) does not block 0.1.0 and is best taken when the state of T3-3 is known. Raising the defaults is a possible addition, only after measuring the stack effect of a larger `Tokenize_Result` (KI-037 precedent); it moves the limit and does not remove it.

Q9. What 0.1.0 claims about SPARK (KI-039, rows 22 and 28).
- Practice: not evidenced. No formal-verification claim was observed in the surveyed frameworks; the sources were not searched for one.
- Options:
  - (a) Claim only what is proved (S, lot P9). The crates `aclida_terminal`, `style`, `common`, `reflow`, `layout` and `docgen` pass `tools/prove.sh` (`docs/known-issues.md:611-615`, not re-run here); `libs/cli` is stated as "0 legality errors, unproved checks remain". The proof lots stay post-release.
  - (b) Prove `libs/cli` before 0.1.0 (L to XL). T3-1, T3-6a2 (M to L), T3-9 (M), T3-12 (L) and the rest of row 28; the unproved-check count would have to reach zero or be documented per check.
  - (c) Make no SPARK claim in 0.1.0 (0). Departs from the project's stated SPARK target (`AGENTS.md`, Ada-Specific, SPARK).
- Recommendation: (a).

Q10. Known-limitations statement for 0.1.0 (rows 21, 24, 25, 1c).
- Practice: not evidenced; no framework's limitation section was read.
- Options:
  - (a) One "Known limitations" section in the 0.1.0 release notes and `README.md`, one sentence per KI with its reference (S, lot P9): KI-041, KI-043, KI-045, KI-047 limit 1.
  - (b) Leave them in `docs/known-issues.md` only (0). The index is a developer document; no guide page states any of them.
  - (c) (a) plus one reference page per limit in `docs/guide` (M).
- Recommendation: (a).

Q11. Publication path (row 30).
- Practice: not applicable (project packaging).
- Options:
  - (a) Publish the sibling crates to the Alire index first, then pin by version (cost outside this repo; the crates are clones of third-party and own repositories, `libs/cli/alire.toml:53-55`; their index presence was not checked).
  - (b) Vendor the siblings under the repository (L; licence and update burden).
  - (c) Release 0.1.0 as a source release on GitHub without an Alire index entry; the path pins stay and the build steps are documented (S).
- Recommendation: (c) for 0.1.0, since the project has no external consumers yet (`AGENTS.md`, "PROJECT STATUS"); take (a) when an index release is wanted.

Q12. Validator message rendering contract (T3-13, row 29).
- Practice: click formats translated text when the error is raised (`from gettext import gettext as _`, `existing/frameworks/click/src/click/exceptions.py:5-6`); picocli resolves help strings from the command's `ResourceBundle` at render time (`existing/frameworks/picocli/src/main/java/picocli/CommandLine.java:3424-3430`). The two differ, and neither source was read for validator results specifically.
- Options:
  - (a) Keep the contract as it is: validator messages are translated at the call, and the validators stay the documented Off boundary B-VAL-2 (S: document it in the guide). After 0.1.0, option (b) is a breaking change for any application that prints `Get_Message` or `Get_All_Errors`.
  - (b) Option A of the T3-11 study: a validator result carries the English default and an Off render function translates (L; `docs/plans/2026-10-31-track3-spark-prep.md:750-753`). The validators become provable; the raw accessors return English.
  - (c) Decide nothing (0). The contract then freezes implicitly with 0.1.0.
- Recommendation: (a), consistent with Q9 (a): a proof of the validators is not a 0.1.0 requirement. The human decides knowing that this closes the free window for (b).

## 7. Not checked / limits

- `existing/` is gitignored and absent from the worktree. Framework evidence was read from the main checkout `/home/heziode/workspaces/aclida-next/existing/` (read-only).
- Framework coverage: clap, click, cobra, cliffy, commander.js, picocli read at the lines cited; optparse-applicative read at the signature and body of `execParserPure` (`Extra.hs:151-159`) and the `execParser` wrapper; oclif not observable (its core package is not in the checkout). Labels in section 3.5 mark what is observed and what is tentative.
- Not built or run. "DONE" for FG-3, FG-5, FG-6 and item 15 rests on requirement text, migration-map text and code contracts, not on test runs. Test bodies for these were not re-read.
- Caller counts (sections 2.3-2.5) come from grep over the source directories listed in section 2, qualified and unqualified names, with comment lines excluded. Ada `renames` and `use` clauses are covered if the identifier is the same. Consumers outside this repository are not visible to the grep; the project has no external consumers before its first release (`AGENTS.md`, "PROJECT STATUS").
- Not verified: the reset mechanism of `Run_Locations`; the body of `aclida-cli-recording.adb` beyond `Start_Run` and `Take_Sequence`; whether the test seam precedent in `plan.md:30-33` fits the five string entry points without changes to the test project.
- Not re-verified: W5-Q6 to W5-Q10 (state read from the tree, row 20), KI-041, the 130 unproved checks of KI-039 (read from the baseline file, `gnatprove` not run), X3, KI-048 (the ratchet was not re-run), and the FG items whose test bodies were not read (FG-4 individual assertions, FG-6 test).
- Not checked for the sweep (section 1.1): whether the tests of `llr_8_parse.50` to `.54` exercise each KI-045 limit (the KI text and the messages in the source were read; the LLR statements and the test bodies were not); the stack cost of a larger `Max_Tokens`; whether `functional`, `anystring` and `termicap` are in the Alire index; the "six" sibling pins of `STATUS.md:32` (five path pins were counted in `libs/cli/alire.toml:51-57`); that `tools/prove.sh` still passes on the six non-`cli` crates (stated by `docs/known-issues.md:611-615`, not run); the `custom_shell` wording of W5-Q9; the individual state of the Track 3 lots other than T3-8, T3-10 and T3-11.
- Serena's `find_referencing_symbols` returned nothing for package-level variables (Ada LSP). References were taken with grep and each cited line was read.
- `lean-ctx` flagged prompt-injection signals on two file reads (the campaign report and the questions file). No instruction from those outputs was followed; the content was used only as evidence.

## H. Human decisions (2026-11-20)

The release target changed while the questions were asked: **there is no 0.1.0**. The sources
open and **1.0.0** ships when `libs/cli` is formally proved (decision on Q9). Every "0.1.0" in
sections 0 to 6 now reads "1.0.0"; the gating rule of section 4 is otherwise unchanged.

| Question | Decision |
|---|---|
| Q1 A15 | Nested `Run` stays rejected as a **permanent contract**, not a release-time limit. Full re-entrancy (O2, per-run frame) is **removed from the backlog**: no ADR for O2. ADR-0013 and the A15 note are updated to say "permanent". A REPL or embedded shell stays outside `Run`. |
| Q2 `Command.Exit_Codes` | Privatise before 1.0.0 (lot P3). |
| Q3 `Parse_Tree` | Keep public, document it as read-only. |
| Q3 string pipeline | Privatise the five entry points behind a test seam (lot P4). |
| Q4 FG-2 | Remove `Integer_Vectors` and keep one `String_Vectors` constructor; each edited call states its capacity (lot P5, option b). |
| Q5 KI-047 | Rewrite limit 2 as closed by the gate (`root_command.adb:8761`, before `Start_Run` at `:7136`); limit 1 stays open (lot P1). |
| Q6 FG-4 | Before 1.0.0, targeted: the weak tests that guard lots P1 to P5; the rest of the batch afterwards. |
| Q7 KI-048 | Fix before 1.0.0: add the missing tests for the 15 files, then ratchet the baseline in a separate commit (lot P7). |
| Q8 KI-045 | No fixed capacity: each of the five capacities is **derived from the input size** (number of argv words, as a discriminant or a per-run heap allocation), so overflow is impossible by construction and AoRTE stays provable. A focused feasibility study comes first, capacity by capacity; it also settles the ownership conflict between ADR-0040:132 and the T3-3 section of the Track 3 plan. |
| Q9 SPARK scope of 1.0.0 | 0 unproved checks on all `SPARK_Mode => On` code of `libs/cli`, and `Off` boundaries reduced to the unavoidable (I/O, calls into user code), each justified in `docs/proof/boundaries.md`. The Track 3 proof lots become 1.0.0 work. |
| Q10 limitations | One "Known limitations" section in the 1.0.0 release notes and `README.md`, one sentence per remaining limit with its reference. |
| Q11 publication | Publish in the Alire index: the sibling crates first, then pin by version. |
| Q12 T3-13 | Translate at render (option A of the T3-11 study): a validator result carries the English default and an `Off` render function translates it; the validators leave the B-VAL-2 boundary and become provable. Required by Q9. |
| Lot P2 (`Run_In_Progress`) | Optional, not decided; no raising path was found. |
