# utf8-string-type — questions and answers (append-only)

Format (`workflow/README.md`): one `## Q<n>` block per question, answered by an `A<n>` line. Answers are recorded
verbatim as relayed by the parent orchestrator. The short decision text after each answer is the stable
`meta.decision` text that requirement yaml cites. Question numbers follow ADR-0045 § Decisions recorded 2026-12-01:
Q1–Q5 are the ADR questions, Q6–Q8 the requirement, plan and forum questions, Q9 the gate on the ADR and the plan.

## Q1 — 2026-12-01 — How should Aclida get SPARKlib's new UTF-8 package before AdaCore releases it?

A1 — 2026-12-01 — human (relayed by parent): Q1 = (a) private, renamed, minimal vendored copy of SPARKlib UTF_8 at a pinned commit, patch traced.

Decision text: `utf8-string-type A1 2026-12-01: private, renamed, minimal vendored copy of SPARKlib UTF_8 at a pinned commit, patch traced`

## Q2 — 2026-12-01 — Should the proved Unicode helpers of anystrings be copied into Aclida, stay a dependency, or move to a shared crate?

A2 — 2026-12-01 — human (relayed by parent): Q2 = (a) copy anystrings' Unicode helpers into libs/common, BUT update the Unicode tables to the latest released Unicode version (human believes there was a recent release; verify the current version on unicode.org — do not assume 15.1), and keep it consistent with umwi (sibling ../umwi, display width / graphemes), which must also be on that same Unicode version. Add to the plan: check umwi's Unicode version; if behind, a umwi update task (sibling lib: own worktree/branch in ../umwi, pin bump in Aclida; human OK given for the update itself, push still needs parent OK). Size it.

Decision text: `utf8-string-type A2 2026-12-01: anystrings Unicode helpers copied into libs/common with tables at the latest released Unicode version (18.0.0), the same version as umwi`

## Q3 — 2026-12-01 — On Windows, what should the raw-bytes getter return, given that the native argument is UTF-16?

A3 — 2026-12-01 — human (relayed by parent): Q3 = (b) lossless Windows ingress from 1.0: bind GetCommandLineW (+ environment via GetEnvironmentStringsW/_wgetenv equivalent), WTF-8 for raw octets (or a Windows-only UTF-16 accessor — pick in the ADR with framework survey), and the return path for UTF-16 Windows calls. Size it in the plan (3–5 d estimate) and plan the Windows CI runner — mind the GitHub Actions quota (private repo, 2,000 min/month, $0 budget, Windows minutes count 2×): propose the cheapest scheme (e.g. Windows job only on main/weekly/dispatch, or a local Windows VM/WSL-less runner) as a question if it needs a human choice.

Decision text: `utf8-string-type A3 2026-12-01: lossless Windows ingress from 1.0 (GetCommandLineW, wide environment), raw octets in WTF-8, UTF-16 return path for wide Windows calls`

## Q4 — 2026-12-01 — What interop with VSS, UXStrings and anystrings ships with 1.0.0?

A4 — 2026-12-01 — human (relayed by parent): Q4 = (a) how-to guide page with verified conversion examples; adapters later on demand.

Decision text: `utf8-string-type A4 2026-12-01: interop through a how-to guide page with verified conversion examples; adapters later on demand`

## Q5 — 2026-12-01 — Does 1.0.0 also guarantee recovery of the raw octets of environment-variable values, not only of argv?

A5 — 2026-12-01 — human (relayed by parent): Q5 = (a) raw octets for argv AND environment-sourced values; Aclida reads HOME/XDG_* raw.

Decision text: `utf8-string-type A5 2026-12-01: raw octets for argv and environment-sourced values; Aclida reads HOME and XDG_* raw`

(Q-R2 of `requirements-changes.md` is the same question; A5 answers it.)

## Q6 — 2026-12-01 — Do you accept the CONOPS changes of § 2 (wording of 5.2 and 7.2, new leaf 3.5)? (requirements-changes.md Q-R1)

A6 — 2026-12-01 — human (relayed by parent): Q-R1 = (a) apply CONOPS changes as proposed (leaf 3.5 under Values; backend clauses removed from 5.2/7.2); wording follows Q3=(b) (no Windows exception needed) and Q5=(a).

Decision text: `utf8-string-type A6 2026-12-01: CONOPS leaf 3.5 added under Values; backend clauses removed from 5.2 and 7.2`

## Q7 — 2026-12-01 — Should the frozen shortcut lot 3b resume now, or wait for the string migration? (migration-plan.md Q-M2)

A7 — 2026-12-01 — human (relayed by parent): Q-M2 = (b) lot 3b stays frozen, rebased after U7, merged before KI-051 K3.

Decision text: `utf8-string-type A7 2026-12-01: lot 3b stays frozen, rebased after U7, merged before KI-051 K3`

## Q8 — 2026-12-01 — Should the reply go out now, after the prototype, or in two parts? (forum-draft.md Q-F1)

A8 — 2026-12-01 — human (relayed by parent): Q-F1 = (c) two forum messages; the parent drafts them with the human — do NOTHING more on forum-draft.md.

Decision text: `utf8-string-type A8 2026-12-01: two forum messages, drafted by the parent with the human`

## Q9 — 2026-12-01 — Human gate on ADR-0045 and the migration plan

A9 — 2026-12-01 — human (relayed by parent): ADR-0045 + migration plan: accepted in principle (the human answered every question on that basis). Keep ADR status Proposed (the orchestrator flips it to Accepted after the delta review SHIPS — do not do it yourself).

Decision text: `utf8-string-type A9 2026-12-01: ADR-0045 and the migration plan accepted in principle`

## Q-W1 — 2026-12-01 — Which runner and which trigger should the new Windows CI job use? (migration-plan.md)

A-W1 — 2026-12-01 — orchestrator (planning decision; Astra second opinion):
- Runner: GitHub-hosted `windows-latest` x64.
- Triggers: every pull request targeting main + every push to main (no path filter: shared strings, build files and pins can break Windows ingress indirectly), plus weekly schedule (runner-image drift) and manual dispatch.
- The Windows check is required before U3w merges and stays required afterwards.
- Job content: build libs/common and libs/cli on Windows (gnat_native 16.1.0 + gnatprove 16.1.0 have Windows x86-64 Alire manifests, installation and duration unmeasured); a child launched through CreateProcessW with a UTF-16 command line and environment block covering empty arguments, quotes, backslashes, non-BMP characters and lone surrogates; assert the exact WTF-8 octets and the UTF-16 code units returned through a wide Windows call. The pure splitter proof stays on Linux. Wine on Linux hosts optional for local feedback only; self-hosted Windows runner rejected (public repo + fork PRs, no host, maintenance).
- Reopen as a human choice only if the repo goes private and the allowance (GitHub Free org: $12/month compute ≈ 1,200 standard Windows minutes at $0.010/min; https://docs.github.com/en/billing/reference/actions-runner-pricing) forces a trade between spending and pre-merge coverage.

Advisor's view: `workflow/utf8-string-type/second-opinion-astra-ci.md`.

Decision text: `utf8-string-type A-W1 2026-12-01: Windows CI on GitHub-hosted windows-latest, every PR to main and push to main plus weekly and dispatch, required check from U3w on`

## Q-UR1 — 2026-12-01 — How should the new CONOPS leaf 3.5 pass `gmake validate-reqs` while its requirements are not implemented yet? (U-R)

Project Aclida, lot utf8-string-type, sub-lot U-R (requirements text only, no Ada). U-R applies `requirements-changes.md` § 2–§ 4: it adds CONOPS leaf 3.5 (text crosses the interface as UTF-8; an ill-formed command-line or environment value reaches the handler as U+FFFD text plus the native octets) and three new HLR statements below it, whose LLRs describe code that U0/U3/U3w will write.

Current behaviour: I put the three new HLRs in the backlog containers `requirements/backlog/hlr/hlr_2_cli_parsing_backlog.yaml` (.1), `hlr_6_cli_env_config_backlog.yaml` (.1) and `hlr_13_nfr_backlog.yaml` (.5), with `status: approved`, as `requirements/README.md` § Backlog prescribes for a requirement with nothing to trace to. Schema and EARS checks pass (0 errors). `gmake validate-reqs` then fails with exactly one error: `requirements/conops.md:130: [ERROR E-TRACE-UNCOVERED] CONOPS node '3.5' is covered by no HLR and no waiver`. README says the remedy is a waiver in `requirements/trace_waivers.yaml` with the reason `backlog: <statement ids>`. A waiver is a reviewed decision that needs a human sign-off (header of `trace_waivers.yaml`, AGENTS.md human-only list). The sandbox also denied me writing that waiver, so I did not add it.

Already decided, not reopened: D1–D4, A1–A9 and A-W1; the CONOPS wording of leaf 3.5 (A6); ADR-0045 accepted.

Options:
- (a) Human adds the waiver for leaf 3.5 to `trace_waivers.yaml` (proposed text: `backlog: realized only by hlr_2_cli_parsing_backlog.1, hlr_6_cli_env_config_backlog.1 and hlr_13_nfr_backlog.5 (leaf added by human decision 2026-12-01, utf8-string-type A6), whose LLRs are approved and land with sub-lots U0, U3 and U3w; removed when the umbrellas move to the traced containers`) and re-signs. Same pattern as leaves 1.4 and 7.3. Cheap, reversible; the waiver is deleted when U3 moves the statements. Recommended.
- (b) Authorize me to put the new HLR and LLRs in the traced containers (`hlr_2_cli_parsing.yaml`, `llr_8_parse.yaml`, …, ids as in § 3.2/§ 4.5) with `status: approved`. Then `trace-check` fails on missing code/test links until U3 lands, so the closing gate stays red for the whole migration. Not recommended.

Without an answer: U-R stays blocked at gate 1. I commit what is done (CONOPS, HLR) and stop before the LLR edits (§ 4) and the road plan, since the gate result would not change.

A-UR1 — 2026-12-01 — orchestrator: option (a); the agent writes the leaf 3.5 waiver in trace_waivers.yaml (pattern of leaves 1.4/7.3), the human signs it off with the CONOPS re-sign (gmake signoff is human-only).
## Q-T2-1 — 2026-12-01 — T2 scope guard: store argument values in the shared String_Type_Vectors, or in a dedicated vector?

Context: lot utf8-string-type, sub-lot U0, task T2 (`Get_Value` ×2, `Get_Value_At`, `Set_Long_Description` ×2 → `UTF_8_String`, values stored as `Stored_String`, decision D-T2 in `u0-design.md` § 2). The T2 table says the values vector is `String_Type_Vectors` (`Arg.Values`, `Typed_Values`, `Default_Values`) and that it holds `Stored_String`.

Problem: `String_Type_Vectors` (`libs/cli/src/aclida-cli-commands-root_command.ads:2203`) is a general-purpose vector of `String_Type`, not only the argument values. Changing its element type changes every writer. Writers outside the T2 units (command.ads/adb, root_command.ads/adb, arguments.ads/adb, constrained-strings.ads/adb), found by grep on libs/cli/src:
- `aclida-cli-completion-engine.adb:364, 366, 371, 373, 380, 385, 625` (7)
- `aclida-cli-command-serialization.adb:1037, 1038, 1044, 1050` (4)
- `aclida-cli-types-constrained-enumerations.adb:231, 944, 955, 1658, 1711, 1765, 1820, 1855` (8)
- `aclida-cli-value_providers.adb:32, 47` (2; `Segment_Vectors` renames `String_Type_Vectors`)
Total 21 > 15, so the scope guard stops T2 before any code change. Nothing is edited in the worktree.

Options:
(a) Change `String_Type_Vectors` to hold `Stored_String` as the T2 table says. Cost: the 21 sites above change type too, plus every read of the shared vector (completion lists, alias lists, serialization). Largest diff; reversible but cross-cutting.
(b) (recommended) Add a dedicated vector type for argument values (`Stored_Vectors`, instance of `Ada.Containers.Vectors` or the SPARK formal vector, of `Stored_String`) in `aclida-cli-arguments.ads`. Writers: `aclida-cli-arguments.adb:326, 333` and the string branches in constrained-strings.adb. `Get_Completion_Values` (`aclida-cli-arguments.adb:723`) copies the stored values into a `String_Type_Vectors` for its existing readers. Stays inside the listed units. Keeps D-T2 (values stored as `Stored_String`); it changes the container name in the T2 table only.
(c) Keep argument values as `String_Type` and convert at the getter. This drops D-T2 (no `Stored_String` in the values path) and the lot would not exercise the type invariant end to end. Not recommended.

Consequence without an answer: T2 stays stopped at the guard. T3, T4 and T5 depend on T2, so the U0 chain is blocked; nothing else in U0 is affected.

Answer needed: (a), (b) or (c). Expected: (b), with the reason that the 21 sites are not argument values.


A-T2-1 — 2026-12-01 — orchestrator: option (b), dedicated Stored_Vectors in aclida-cli-arguments; shared String_Type_Vectors untouched until U5.

A-T2-2 — 2026-12-01 — orchestrator: default values take the SPARK way (Pre), not a run-time failure path. The default-value creators of constrained-strings get `Pre => Aclida.UTF_8.Is_Well_Formed (To_String (Default))` (or the equivalent on the String_Type value); the facade Append keeps its Pre. Declarations are developer code: an ill-formed default is a caller bug the caller's proof must exclude. No defensive guard, no silent fallback. Test: a non-ASCII default round-trips exactly. Make_Topic Pre accepted.

A-T2-3 — 2026-12-01 — orchestrator: diagnose the aclida-cli-context.adb:562 SPARK_Mode error on HEAD 3382ae95 in this worktree (git stash, build, pop) before any fix. If HEAD builds, the cause is our change and is fixed in our new code. If HEAD also fails, stop and report the log (main-branch defect).

## Q-T2-2 — 2026-12-02 — T2: Command.Long_Description as Stored_String breaks the build of aclida-cli-context.adb (GNAT 16)

Finding (A-T2-3 diagnosis, this worktree):
- HEAD 3382ae95 builds: `alr build` RC 0, `aclida-cli-context.adb` compiles (log `head-diag.log`).
- With our changes: `aclida-cli-context.adb:562:04: error: incorrect application of SPARK_Mode at line 18` / `value Off was set for SPARK_Mode on "Report" at aclida-cli-context.ads:657`.
- Bisect: new `aclida-cli-command.ads` + HEAD `aclida-cli-command.adb` → error. HEAD `command.ads` + new arguments/common/strings → `context.adb` compiles. So the trigger is the `Command` spec.
- Cause (likely, not proven): `Command.Long_Description : Aclida.UTF_8_Storage.Stored_String` (D-T2). `Stored_String` has a Type_Invariant (T1). `Execution_Context` (`aclida-cli-context.ads:285-290`) holds `Command_Definition : Cmd.Command` by value, and `Report` (`aclida-cli-context.ads:656-657`, `SPARK_Mode => Off`) takes `Ctx : in out Execution_Context`. GNAT 16 then rejects the code generated for the invariant of the record inside the SPARK-Off body.
- Not caused by the arguments change: `Argument` values are reached through handles, and context compiles with the new `arguments` spec.
- Also fixed in our code (not a question): a record default `Value_Vectors.Empty_Vector` was used before its body (Program_Error warning); now a private constant.

Options:
(a) Keep `Stored_String` in `Command` (D-T2). Change `Execution_Context` so it no longer holds a `Command` by value (e.g. the registry id only). Cost: a context refactor outside T2; reversible but wide.
(b) `Command.Long_Description` stays `String_Type` (no invariant); `Set_Long_Description` keeps its `UTF_8_String` parameter, so the entry is proved by the caller's contract. Cost: deviates from D-T2 for the long description only; the invariant is not exercised there; the values path (`Stored_Vectors`, constrained strings) keeps Stored_String. Reversible at U5.
(c) Change T1: drop the Type_Invariant of `Stored_String` (contracts on `To_Stored`/`Append`/`Value` instead). Cost: reopens T1 and ADR-0045 option S2.
(d) Keep as is, file a reduced GNAT 16 reproducer, and wait. Cost: T2 blocked; no gate can pass.

Recommendation: (b) now; (a) or (c) in U5 if the invariant is needed for the long description.

Without an answer: T2 stays blocked at the build. Remaining T2 items that do not need the build (examples call sites, tests) can be prepared, but no gate and no commit.

Answer needed: (a), (b), (c) or (d).

A-T2-4 — 2026-12-02 — orchestrator: option (e), keep D-T2 (Command.Long_Description stays Stored_String). Root cause (architect, reproducer `workflow/utf8-string-type/gnat16-spark-mode-repro/`): GNAT 16.1.0 expansion defect under -gnata. A visible primitive with SPARK_Mode => Off, in a package whose body is SPARK On, of a type with a part that has a Type_Invariant (or a Post), has its body split into an outer and `___wrapped_statements`; the Off pragma moves to the inner one and Check_Pragma_Conformance rejects the outer. The source is legal. Only Report and Report_Error (aclida-cli-context.ads:656, :661) match. Fix: move both Off subprograms into a nested non-primitive `Diagnostic_Reports with SPARK_Mode => Off` and re-export by renaming in the visible part; bodies unchanged; no call-site change. Validated by the architect on a copy of the tree (libs/cli RC 0).

## Q-T2-3 — 2026-12-02 — T2 gate step 2: the F5 probe (llr_9_val.17) feeds an ill-formed byte that the new seam rejects first

Context: `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb:1675-1708` (probe F5). The test builds `Bad : constant String := "--x " & Character'Val (16#FF#)` and asserts that a string leaf (Equals, Length_Less_Than, Starts_With, One_Of) is never blocked by a conversion failure (`Equals: not blocked`). After T2 the value is stored as Stored_String, so `Argument.Add_Value_From_String` (and the constrained-string seams) reject an ill-formed value with `Validation_Failure ("argument value is not well-formed UTF-8")` before any leaf is evaluated. Observed: `Equals: not blocked, got 2 error: argument value is not well-formed UTF-8`.

The test assertion is unchanged (I have not edited it). Gate step 2 is red on this one test: 2984 run, 2983 pass, 1 fail. All other tests pass, including the new non-ASCII default, value, long-description and ill-formed rejection tests.

Options:
(a) Keep the seam and change the probe input to a well-formed value that still fails a conversion (the probe's intent is "a string leaf is not blocked by a failed conversion of the value"). Cost: one test input changed; the assertion is kept. Reversible.
(b) Keep the probe input and move the ill-formed-byte case to the ingress path (T4, D-T4). Cost: F5 stays red until T4; T2 cannot pass the gate.
(c) Let Add_Value_From_String store ill-formed text without the check. Cost: violates the Stored_String invariant; rejected by the design (no silent acceptance).

Recommendation: (a). Without an answer: T2 gate stops at step 2 (one red test); no commit of the tests group.

A-T2-5 — 2026-12-02 — orchestrator (answers Q-T2-3): none of (a)/(b)/(c). An ill-formed value is never rejected (ADR-0045 D3 / § 4): it becomes text in which each maximal ill-formed subpart is replaced by one U+FFFD; the exact native octets are kept separately for Get_Raw_Value (T3). The seams `Add_Value_From_String` (aclida-cli-arguments.adb:330) and the constrained-string write seams (aclida-cli-types-constrained-strings.adb:1425, :1504, :2632) call a replacement function `Aclida.UTF_8.To_Well_Formed (S : String) return UTF_8_String` (name may change) instead of returning Validation_Failure. The probe F5 input and assertion stay unchanged and should pass once the seams replace. The architect adds that function in libs/common (T1 domain) after the T2 stop. Tests asserting the "not well-formed UTF-8" Validation_Failure change to assert the exact U+FFFD-replaced text (new tests of this task).

A-T2-6 — 2026-12-02 — orchestrator (MASKING): the 4 locations are the existing Report/Report_Error Off boundaries relocated into Diagnostic_Reports with unchanged bodies (A-T2-4), not a new Off boundary. PRE_REVIEW_ALLOW="MASKING" is authorised for exactly these 4 locations; the report shows the evidence that the two bodies are identical apart from indentation.

Q-T3-1 — 2026-12-02 — U0 T3 coder (lot utf8-string-type / U0 T3): how to store the raw octets so that the SPARK proofs discharge.
- What the code does now: the raw copy (ADR-0045 § 4, stored only when ingress replaced something) must hold possibly ill-formed octets, so it cannot be Stored_String (its type invariant forbids ill-formed octets). I added `Aclida.CLI.Raw_Octets` (private, Unbounded_String inside, no invariant) and put it in the element of the stored vectors (`Aclida.CLI.Stored_Values.Stored_Value` = text + raw, in `Stored_String_Vectors`) and in the arena `Value_Record` (`Raw_Vectors`). The behaviour is right: `gmake test` passes 2988/2988 with the new tests (Get_Raw_Value octets exact, raw-only-when-replaced in the arena).
- The blocker: the SPARK formal containers do not prove with these elements. `gmake prove-unit` on `aclida-cli-stored_string_vectors.ads`: 14 unproved (step limit; parameter checks of the element "=": "postcondition might fail, cannot prove Left.Text = Right.Text"). `aclida-cli-argument_arena.ads`: 6 unproved (Move_Slot record equality `To.Value = From.Value'Old` at argument_arena.adb:54, Append_Text/Has_Raw_Copy postconditions, parameter checks of `Raw_Vectors`). The baseline has no entry for either unit, so `prove-diff` would count these as NEW. The predefined `"=" => "="` is rejected for these private element types. Stored_String elements (the T2 container) prove; any element that has a record wrapper or a raw Unbounded_String-based type does not.
- Uncommitted working tree (nothing committed, nothing pushed): libs/cli/src/aclida-cli-raw_octets.ads/.adb, aclida-cli-stored_values.ads/.adb (new), aclida-cli-stored_string_vectors.ads/.adb, aclida-cli-argument_arena.ads/.adb, aclida-cli-types-constrained-strings.ads/.adb, tests aclida_types_constrained_strings_tests.adb, aclida_argument_arena_tests.adb.

Options:
(a) Keep the present element types and add proof support (loop invariants, ghost lemmas for Value/Raw equality, or a Stored_Value-level `Default_Initial_Condition`). Cost: unknown, prover-bound; may not converge.
(b) Parallel containers: `Value_Vector` becomes a record {Texts : Stored.Vector (Stored_String, proved as T2); Raws : Stored.Vector}, where Raws holds the raw copy as a Stored_String in a lossless well-formed encoding (each octet b becomes the code point b, so a raw copy is well-formed UTF-8), and an empty entry means "no raw copy". Raw_At decodes the entry back to octets. Cost: encode/decode loops to prove, a refactor of Value_Vector (today a derived type of the stored vector, with conversions at ~10 sites in constrained-strings.adb), and the arena changes to the same shape.
(c) Bounded storage: a fixed array of raw octets capped by MAX_VALUES and the argument length limit (Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH). No container proof needed; costs memory per argument (MAX_VALUES x MAX_INPUT_LENGTH worst case) and a new capacity rule.

My recommendation: (b). It keeps the proven element type (Stored_String) and the proven container pattern, and the encoding is small and lossless. Cost: about one lot of proof work and a Value_Vector refactor. (c) is the quickest to prove but commits memory to the worst case on every argument.

Until answered, the T3 work stays uncommitted; the gate is not run past the proofs (step 3 and 4 fail as above). Pre-review, build, test: not run on the final state.
A-T3-1 — 2026-12-02 — orchestrator (session 3): not a human question (internal storage design, no public API change). Option (c) rejected: worst-case bounded buffers sized by caller data break the AoRTE/no-bounded-buffer rule. Escalated per u0-design § 2 T3 ("Opus if the arena proof resists") to a fresh Opus architect, who picks between (b), (a), or a simpler carrier (e.g. a separate formal vector whose element is plain `String`, predefined "=" — no private wrapper), criteria: proved with 0 unproved, prove-diff NEW = 0, no Assume/Annotate, smallest diff; the choice and its reason are recorded in u0-design.md § 2 T3.

## Q-T4-1 — 2026-12-02 — U0 T4: how the raw argv octets travel from `Run` to the value seams (plumbing size + public API shape)

Context: lot utf8-string-type / U0 T4. Goal: `Run` keeps the native octets of each argument as the raw value and the U+FFFD text as the value, into the argument records.

Current behaviour (traced, nothing edited): `Run` (root_command.adb:9176) builds `Str_Vec.Vector` of `String_Type` (text, already decoded by anystrings) and calls `Run_With_Argv (Root, Raw_Argv)` -> `Run_Core` -> lexer/parser/AST -> 14 call sites of `Args.Add_Value_From_String (Arg, Value : String_Type, Outcome)` in root_command.adb. That procedure is a dispatching primitive overridden in 9 further units (booleans, enumerations (+ boolean_forms), fixed_point, floats, integers, modular, strings, completion registry). The seams derive raw from `To_UTF_8 (Value)`, so for `C3 28` the raw copy is lost (text `EF BF BD 28` is all they see). Two further facts: (1) the value of `--opt=VALUE` is a substring of the token; the raw octets of that substring must be sliced at the matching raw offset, but text and raw offsets differ once a U+FFFD (3 octets) replaces 1..n octets, so the lexer must carry an offset map or a parallel raw token; (2) plain `Argument` (arguments.adb:324) has no raw storage and no `Get_Raw_Value` today; ADR-0045 § 4 D3 b names it only for constrained strings.

Options:
(a) Parallel raw vector through the whole parse: `Run_With_Argv`/`Run_Core` take `Raw_Native : Str_Vec`-like vector; lexer tokens gain a `Raw` slice (offset-mapped); `Add_Value_From_String` gets a second parameter `Raw : String` in all 11 units + 14 call sites + tests. Faithful and lossless; touches ~20 units (above the ~15 escalation bound) and changes a public dispatching primitive.
(b) Keep `Add_Value_From_String (Arg, Value)` untouched; add a second dispatching primitive `Add_Value_From_Ingress (Arg, Value, Raw, Outcome)` whose default calls the first (raw = text), overridden only in `Argument` and the constrained-string unit; the parser calls it only for string-typed arguments. ~8 units, no change for numeric types (a numeric value that is ill-formed cannot parse anyway). Still needs the lexer raw slice.
(c) Restrict U0 T4 to the entry: only whole-token values (positional, `--opt VALUE`, not `--opt=VALUE`/short-attached/bundled) carry raw; the attached forms keep text-derived raw. Smallest, but the prototype would not show the `--opt=caf\xE9` case end to end, which is the e2e of T5.

Recommendation: (b) with the lexer carrying a raw slice per token (offset map computed once at ingress, where the decoder runs); plus `Get_Raw_Value` on plain `Argument` mirroring the constrained-string API (`Get_Raw_Value (Arg) return String`, `'First = 1`, Pre `Is_Set`). Cost: the offset map must be proved (or kept in an Off body per A-T2-4).

Also open (non-blocking): command.adb:~160 `pragma Assert (Is_Ok ...)` replacement as in `Decode_Stored` is independent and I will do it in the same lot once (a)/(b)/(c) is answered.

Without an answer: T4 does not start; no code changed, no commit.

Answer needed: (a), (b) or (c) (and OK for `Get_Raw_Value` on plain `Argument`).
A-T4-1 — 2026-12-02 — orchestrator (session 3): option (b), narrowed.
- New ingress primitive `Add_Value_From_Ingress (Arg, Value, Raw, Outcome)`: default body in `Argument` forwards to `Add_Value_From_String` (raw ignored, no raw storage on plain arguments); override only in constrained-strings (stores raw through T3 `Append_Ingress`). Declare it in the private part if the overriding unit can see it; otherwise visible, documented as a framework ingress hook not meant for clients — flagged to the human in the U0 merge report as a public-surface addition.
- No `Get_Raw_Value` on plain `Argument`: ADR-0045 § 4 names it for constrained strings only; adding it is a public API decision left to the human (open item in the U0 report).
- Raw per token: the lexer carries the raw argv element beside the decoded token. Attached values are sliced on ASCII delimiter bytes (`=`, the short-option prefix): one-U+FFFD-per-maximal-subpart replacement never consumes or creates an ASCII byte, so the delimiter index in raw is found by scanning raw for the same delimiter — no offset map. A case that cannot be made exact (e.g. a non-ASCII short-option cluster) keeps text-derived raw and is listed as a deviation with a test showing the behaviour.
- Escalation bound raised to ~10 units for T4.

## Q-U0-1 — 2026-12-02 — U0 tests cannot cite the UTF-8 LLRs until they leave the backlog: move them to the traced containers?

Context: lot utf8-string-type, sub-lot U0 rebased on main 3feea5fd (U-R applied). `u0-design.md` § 1.2 maps the 42 U0 tests
to `llr_8_parse.<n1>`, `llr_8_parse.<n2>`, `llr_39_nfr.<n1>`, `llr_39_nfr.<n2>`. Those ids do not exist on main: U-R put the
statements in `requirements/backlog/llr/` (`llr_8_parse_backlog.1` and `.2`, `llr_39_nfr_backlog.11`, `.12`, `.13`), outside
the trace chain (README § Backlog). Tried: `--@covers llr_8_parse_backlog.1` on `Test_C3_28` → `E-TRACE-DANGLING: up-ref
'llr_8_parse_backlog.1' resolves to no LLR node` (`gmake trace-check`, RC 2). Reverted.

Done in U0 (gate green): all 42 pending tags replaced by `--@covers none: backlog <id> (<reason>)`, the § 1.2 mapping kept
in the reason. Files: libs/common/tests/src/{aclida_utf_8_tests,aclida-utf_8_storage_tests,aclida_utf_8_substitution_tests}.adb,
libs/common/src/aclida-utf_8-literal_probe.ads, libs/cli/tests/src/{aclida_argv_ingress_tests,aclida_command_tests,
aclida_types_constrained_strings_tests}.adb.

Options:
- (a) Move the backlog statements that U0 implements (`llr_8_parse_backlog.1`, `.2`; `llr_39_nfr_backlog.11`, `.12`) into
  `requirements/llr/llr_8_parse.yaml` and `llr_39_nfr.yaml` under new ids, as the README § Backlog prescribes when code lands;
  then the tags cite `llr_8_parse.<new>` / `llr_39_nfr.<new>` as in § 1.2. This is a requirements edit (forbidden to this agent;
  meta.decision needed). Recommended: U0 implements them.
- (b) Keep `none: backlog …` until U3 (the implementation lot) moves the statements. Gate stays green. The U0 tests then give no
  trace evidence for the UTF-8 LLRs until U3.

Two spec gaps found while mapping (independent of the choice above):
- `Test_Delimited_Field_Is_Text_Derived` (aclida_argv_ingress_tests.adb): a field of a split value gets a text-derived raw
  value, not its own octets. `llr_8_parse_backlog.2` says "for each value the framework retains the octets received". Is the
  text-derived raw value acceptable for a split field (then the LLR needs a clause), or must the raw octets be sliced?
- `Test_Shortcut_Expansion_Fallback`: a rewritten argv (shortcut expansion) has raw = the text's own octets. Same question.

Without an answer: U0 stays at the gate with the `none: backlog` tags; nothing else is blocked.

Answer needed: (a) or (b), and the verdict on the two split/rewritten raw-value cases.
A-U0-1 — 2026-12-02 — orchestrator (session 3): option (b). U0 is the prototype; the U-R lot (signed by the human) placed llr_8_parse_backlog.1/.2 and llr_39_nfr_backlog.11/.12 in the backlog, and U0 does not fully meet backlog.2 (split delimited fields and shortcut-rewritten argv get text-derived raw octets, tests Test_Delimited_Field_Is_Text_Derived / Test_Shortcut_Expansion_Fallback). Moving them into the traced LLR files now would claim coverage U0 does not deliver. Tags stay `none: backlog <id> (reason)`; the move happens in the lot that completes them. Both points are listed for the human in the U0 merge report (reversible: a later lot moves the statements and retags).

Q-U0-cov — 2026-12-02 — orchestrator (session 4, f4b5507f), relayed to the human via parent fc402795.
`gmake check-coverage` on U0 (4aa53d0d) reports 164 new violations in the four vendored SPARKlib units
(aclida-utf_8-vendored_sparklib-unicode-utf_8.adb 142, -unicode-utf_8.ads 18, -unicode-models.ads 2, -unicode.ads 2).
They have no runtime caller (only user: the private bridge, whose single operation is Ghost) and are in common's proof
gate. Options: (A) narrow temporary coverage exclusion of these 4 files, documented in ADR-0045 + vendor README;
(B) MC/DC tests through a test-only seam; (C) baseline reset (not recommended). Recommended (A); Codex Terra advisor
b3236112 concurred after finding the Ghost-only caller.
A-U0-cov — 2026-12-02 — human (verbatim): Human answer (2026-12-02) to the vendored-SPARKlib coverage question: **A**. Narrow, temporary exclusion of exactly the 4 vendored files (aclida-utf_8-vendored_sparklib-unicode-utf_8.adb/.ads, -models.ads, -unicode.ads) from coverage: gnatcov `--excluded-source-files` at instrumentation + matching `tools/check_coverage.py --exclude`, as a named list (no glob wider than those files); documented in ADR-0045 and the vendor README as deactivated third-party code (only caller Ghost), backed by proof + provenance, to be removed together with the vendored copy when released SPARKlib replaces it. Record it verbatim in questions.md (A-U0-cov) when the worktree is free, one commit, fresh Terra review, then the final closing gate. Coverage must then show only the pre-existing booleans/boolean_forms red; tools/coverage_baseline.json is NOT edited for these files.

## Q-U1-1 (lot utf8-string-type, sub-lot U1): reflow test suite fails on `standard` once its anystrings pin is removed

- Goal in plain words: remove the anystrings 5-backend matrix; build and test on `standard` only, with unchanged behaviour on `standard`.
- What happened: `gmake test` (U1 working tree) runs libs/reflow/tests on `standard`: 87 tests, 80 pass, 7 failed assertions, all in reflow:
  - `Truncate: styled emoji + ellipsis preserves ANSI and cluster atomicity` (aclida_reflow_test_support.adb:60): emoji cluster split on `standard` (bytes ?? instead of the emoji's cluster).
  - `Width-052: 3 CJK chars (6 cols) at Width=4 must be broken across lines` (aclida_reflow_width_tests.adb:277) and `Width-052: 5-CJK paragraph wraps as 2+2/2+2/2+2` (aclida_reflow_test_support.adb:60): umwi cluster-driven width path not taken on `standard`.
- Cause: libs/reflow/tests/alire.toml had `[environment.'case(os)'.'...'] STRING_TYPE.append="wide_wide_string"` (and libs/reflow/examples/paragraph_demo/alire.toml had `"wide_string"`). I removed both pins as part of U1. Those expectations were written for the wide backend; they never ran on `standard`.
- Current behaviour on `standard`: the tests above fail; the rest of the gate (e2e, prove, self-tests, pre-review) has not been run.
- Options:
  (a) Restore the `wide_wide_string` pin in libs/reflow/tests/alire.toml only: the suite stays green, but one backend is still selected in the build (against the U1 goal) and the pin must be removed in a later sub-lot.
  (b) Change the Ada test expectations so they hold on `standard`: forbidden in U1 (no Ada source change); would be a behaviour decision for the reflow owner.
  (c) Mark the 7 assertions as wide-only and skip them on `standard`: needs an Ada change too; loses coverage.
  (d) Accept the failure temporarily and move the reflow suite to a later sub-lot (needs gate waiver).
- Cost/reversibility: (a) is one manifest line, fully reversible; (b)/(c) touch Ada tests; (d) leaves the closing gate red.
- Without an answer: the U1 gate stops at `make test`; no commit of the test-affecting change is made; the remaining gate steps (e2e, prove, self-tests, pre-review) are not run.
- Recommendation: (a) for U1, with the pin removal scheduled in the sub-lot that changes reflow tests.

A-U1-1 — 2026-12-03 — orchestrator (planning decision): (a) for libs/reflow/tests and libs/reflow/examples/paragraph_demo. The pins keep today's behaviour (these crates have always built anystrings on a wide backend); reflow on standard has the known defect of study § 2.7, whose fix and the "é"/"→" regression tests belong to U4 (migration-plan § 2 row U4). U4 removes both pins and must make the 7 assertions pass on the single representation. (b)/(c) change Ada tests (out of U1 scope); (d) would leave the closing gate red.

## Q-U2-1 — 2026-12-03 — U2: the UTF-8 validator is not SPARK, and its error offset has no requirement

Context: sub-lot U2 (libs/common) ports anystrings' validator `Anystrings_UTF_8_Validate` as `Aclida.UTF_8.Validation`. The
source has no `SPARK_Mode` (neither spec nor body), and it returns the error class only. U2 adds `Offset`, the index of the
first octet of the ill-formed sequence, and its AUnit suite checks each class with an exact offset
(`libs/common/tests/src/aclida_utf_8_validation_tests.adb`). The offset is not in any requirement: the tests are tagged
`llr_39_nfr_backlog.11`, which states only the well-formedness predicate.

Current behaviour: `gmake prove-unit UNIT=libs/common/src/aclida-utf_8-validation.adb` has nothing to prove (no SPARK
checks; the tool reports "no checks generated" on one run and "all proved, 0 unproved" on a cached run). The offset is
checked by tests only.

Options:
  (a) Keep the validator non-SPARK (as in anystrings), and add an LLR for the error offset (requirement change, human).
  (b) Mark `Aclida.UTF_8.Validation` `SPARK_Mode => On` and prove it in T2 (new proof work: the validator is a loop over
      octets with index arithmetic, not yet a proof target).
  (c) Keep (a) and state in the CONOPS/HLR text that the offset is the first octet of the ill-formed sequence.

Cost/reversibility: (a) and (c) are text and tags, reversible. (b) is new SPARK code in a unit that the proof campaign
(T2) has not yet covered; reversible by removing the aspect.

Without an answer: U2 ships with the validator non-SPARK and its offset covered by tests only. Nothing in the U2 gate
depends on the answer.

Recommendation: (c) for U2, and (b) scheduled with T2 if the validator is to be a proof target.

A-U2-1 — 2026-12-03 — U2 orchestrator (technical decision within recorded policy; revisable by the human through the
parent): option (b) plus a requirement clause. `Aclida.UTF_8.Validation` becomes `SPARK_Mode => On` and is proved in
U2-T2 (rule: the framework is free of run-time errors by design, and libs/common is a proof target). The error
offset ("index of the first octet of the first ill-formed sequence; the input is well formed iff no offset is
returned") is added as an LLR clause in the UTF-8 backlog LLR family (requirements are editable before release, A8;
traced with `meta.decision`), so the offset tests cite it exactly. No CONOPS/HLR change (option (c) is not taken: the
CONOPS is the human's text).

## Q-U2-2 — 2026-12-03 — U2: the seams of `Aclida.Errors`, `Aclida.Conversion` and `Aclida.Containers.String_Vectors` need a length bound that the proof cannot discharge at the callers

Context: sub-lot U2 (libs/common without anystrings). `Make_Error`, `With_Context`, `Conversion` failure messages and the
cli seam `Aclida.CLI.Text_Seam` build a UTF-8 text from a caller's text. Each concatenation needs the ghost lemma
`Aclida.UTF_8.Lemma_Concatenation`, whose precondition is `Right'Length <= Positive'Last - Left'Last`. The
caller's text has no length bound, so the precondition cannot be proved at the call site.

Current behaviour: `tools/prove.sh common -- -k` proves to "all proved" with 26 unproved checks (the baseline count).
`gmake prove-diff CRATE=common` reports 18 NEW findings against `tools/proof_baseline/common.txt` (21 before one
container change, `Same_Text`, cleared 3 instantiation checks). Of the 18:
  - 7 x `precondition might fail, cannot prove Source'Length <= Natural'Last - Prefix'Length - Suffix'Length`
    (`Framed` in `aclida-conversion.adb`, the failure-message concatenation);
  - 1 x `precondition might fail, cannot prove Right'Length <= Positive'Last - Left'Last` (the same lemma call);
  - 1 x `range check might fail, cannot prove upper bound for Head & Suffix` (`Framed`);
  - 3 x `float overflow check ... must be bounded` in the generic `Convert_Exact_Result`: the same obligations as
    three baseline entries, the prover-status tail differs ("step limit" to "step and memory limit"); the code of
    these units is unchanged by U2;
  - 6 x `aclida-containers-string_vectors.adb/.ads` (3 preconditions of `Vectors.Append`, `Element`,
    `Replace_Element` in the bodies, 3 postconditions of `Is_Empty`, `Last_Index`, `Length`): not yet analysed.
  The cli per-unit proof of `aclida-cli-text_seam.adb` adds 1 NEW (`precondition might fail`, the call
  `To_Well_Formed (To_UTF_8 (Item))` against `MAX_INPUT_LENGTH`).
The gate of sub-lot U2 is not green on NEW = 0 for `common`.

Options:
  (a) Accept the length obligations as new proof debt: record them in `tools/proof_baseline/common.txt` in the U2
      baseline update (a human-visible change to a baseline; the brief forbids adding entries, so this needs the
      human's OK). Consequence: no code change; the unproved count stays at 26 but the key set changes.
  (b) Put a length contract on the seams: `Source'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH` (or a
      smaller bound) as a precondition of `Make_Error`, `With_Context`, the `Conversion` entry points and
      `Text_Seam.To_UTF_8_Text`. Then the `Framed` obligation is provable inside `Aclida.Conversion` (with the
      prefix literals' lengths), and each cli caller discharges the bound with the U0 guard pattern
      (`if Text'Length > MAX_INPUT_LENGTH then <validation failure>`). Consequence: a public precondition on
      `Conversion`; about 90 cli call sites change again; cost about 1 day; reversible.
  (c) Bound the messages (truncate or reject long texts inside `Make_Error`). Rejected by the brief (no silent
      truncation); listed for completeness.

Cost/reversibility: (a) is a baseline change, reversible by a later baseline update; (b) changes public contracts
of `Aclida.Conversion`, `Aclida.Errors` and `Aclida.CLI.Text_Seam`, reversible by removing the preconditions.

Without an answer: U2 keeps the 18 NEW findings and does not update the baseline. The U2 commits build and every
test suite passes (`gmake test` 0, `tools/run_e2e.sh` 0, `gmake validate-reqs` 0, `gmake pre-review` 0).

Recommendation: (b) for the public API, because a precondition is the SPARK way here (ADR-0045 section 2, P2) and
the cli guard pattern already exists (`aclida-cli-types-constrained-strings.adb:1459`). The 6 string-vector
findings are to be analysed in the same step.

## Q-U2-3 — 2026-12-03 — U2: the explicit `Argv` overload cannot carry ill-formed octets any more; which contract for the raw copy?

Context: `Aclida.CLI.Commands.Root_Command.Run (Root, Argv : String_Vectors.Vector)` takes the argument vector
explicitly. Before U2 its elements were `String_Type` (any octets), and the ingress tests appended ill-formed octets
(`C3 28`, `E2 82`, ...) to it, expecting the text (`U+FFFD`) and the raw octets (`Get_Raw_Value`) to be kept.
`String_Vectors` now stores well-formed text only (its elements are `Stored_String`).

Current behaviour (U2 as committed, see `4de4b579`): the explicit overload converts each element with its octets
(`Injected_Native`); an ill-formed octet cannot reach it. The process entry point keeps the raw octets of an OS
argument in its `Native` vector and passes the substituted text in `Raw_Argv` (unchanged design, ADR-0045 section 4).
The ingress tests now pass `To_Well_Formed (octets)` to the explicit overload and assert that the raw value is that
text (`aclida_argv_ingress_tests.adb`, `aclida_captured_run_tests.adb`, `aclida_argv_ingress_tests.adb`: 2 raw
assertions adapted). The OS path is not exercised by these tests (`Ada.Command_Line` cannot be injected).

Options:
  (a) Keep the adaptation: the explicit overload carries text; the raw copy of an explicit argument is its text.
      Consequence: `Get_Raw_Value` of an explicit ill-formed argument is the U+FFFD text, not the octets it received;
      the tests say so. Reversible.
  (b) Add a parallel raw-octet vector to the explicit overload (`Run (Root, Argv, Raw : Native_Vectors.Vector)` or
      an optional parameter). Consequence: a public API change in cli (`Run` overloads, docs/guide/reference/api-command.md
      and the examples' callers); reversible but costly.
  (c) Keep the tests on the OS path through a test seam that injects `Native` (a test-support entry point). Consequence:
      a new test-only entry point; the explicit overload stays as in (a).

Without an answer: (a) stays in the commits; the explicit overload documents the text contract only in the test
comments. No gate depends on the answer.

Recommendation: (a) now (matches the brief's String_Vectors contract), and (c) later if the raw-octet guarantee must
be tested through explicit argv.

## Q-U2-4 — 2026-12-03 — U2-T3b: the seam bound is stated on `To_UTF_8 (Item)'Length`, but the caller holds only `Length (Item)`: which bound does the seam take?

Context: sub-lot U2-T3b. `Aclida.CLI.Text_Seam.To_UTF_8_Text` and `Make_Error (String_Type)` now carry the precondition
`To_UTF_8 (Item)'Length <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH` (libs/cli/src/aclida-cli-text_seam.ads), and
`Aclida.CLI.Types.Validation_Failure` and its `Parse_Results.Failure` carry the same bound on `To_UTF_8 (Message)'Length`
(aclida-cli-types.ads). The proof of the changed cli units with these preconditions is clean except one caller:
`libs/cli/src/aclida-cli-completion-shells-registry.adb:128`
(`Collision_Error`: `return Aclida.CLI.Text_Seam.Make_Error (Join (Join (Prefix, Lowered (Value)), Suffix));`).

Current behaviour: `Collision_Error` has the caller fact `Pre => Length (Value) <= Max_Name_Length` (`Max_Name_Length` is
256, aclida-cli-completion-shells-backend.ads:109), and `Join` and `Lowered` have length postconditions. The proof therefore
knows `Length (Join (Join (Prefix, Lowered (Value)), Suffix)) <= 256 + 34 + 22`. It does not know
`To_UTF_8 (...)'Length`, because `To_UTF_8` is a renaming of `Standard_String_Operations.To_UTF_8` (anystrings,
string_types.ads of the standard backend) and nothing in this repository states its length. Result:
`aclida-cli-completion-shells-registry.adb:128:34: medium: precondition might fail (provers reached step limit)`, which is 1
NEW finding of the cli proof diff. Nothing in the cli gate depends on it otherwise.

Options:
  (a) State the seam bound on the String_Type length: `Length (Item) <= MAX_INPUT_LENGTH` (and the same on `Message`).
      On the standard backend, the only one since U1 (ADR-0045), the octet count is `Length` (Unbounded_String), so the bound is
      the same octet bound; the caller's fact then discharges it. Consequence: a one-line change in the three contracts
      above; the statement depends on the standard backend (an assumption recorded in the seam's comment); reversible.
  (b) Keep `To_UTF_8 (Item)'Length` and ask the anystrings owner for a length postcondition on `To_UTF_8` (external
      repository; the fact is true on the standard backend). Consequence: the bound stays backend-neutral; blocks U2 on an
      external change; reversible.
  (c) A runtime guard in `Collision_Error` (`if Length (Value) > ...`). Rejected here (the caller already has the fact; a guard
      adds nothing the proof cannot use).

Without an answer: the cli prove-diff has 1 NEW finding (aclida-cli-completion-shells-registry.adb:128) and the common prove-diff
keeps its `Framed` findings (see Q-U2-2). The tests and the build are unaffected.

Recommendation: (a), because the standard backend is the only one in the tree and `Length` is the fact the callers hold.

A-U2-4 — 2026-12-03 — U2 orchestrator (technical, within migration-plan § 1 principle 2): option (a), done without an
unproved assumption. The seam preconditions are stated on `Length (Item)` (resp. `Length (Message)`) `<= MAX_INPUT_LENGTH`,
and the seam bodies obtain the octets with `Ada.Strings.Unbounded.To_String (Item)` (the `standard` String_Type is a
visible `Unbounded_String`, anystring `src/strings/standard/string_types.ads:34-35`; GNAT 16's `To_String` states its
length), as principle 2 prescribes, instead of anystrings' `To_UTF_8`, which has no length postcondition
(`standard_string_operations.ads:226`). Option (b) (anystrings change) is not needed; (c) (guard) is rejected.

Orchestrator ruling U2-T3b float findings — 2026-12-03: the 2 NEW `aclida-conversion.adb:559:24` float-overflow lines
whose baseline twins (same file, line, column, check, instance) are in the FIXED set differ only in the prover-status
tail. They may be carried by a `gmake prove-baseline-update CRATE=common` run made ONLY when every other NEW is 0; the
resulting baseline diff must contain removals (FIXED) plus exactly those twin swaps, shown in full in the report and
checked by the reviewer. No other baseline entry may be added.

Amendment to the float ruling — 2026-12-03 — parent fc402795: baseline changes are HUMAN decisions in this project,
even wording-only swaps. The swap is NOT applied; it is put to the human in the U2 ready-to-merge report (the
remaining NEW line(s) of `gmake prove-diff CRATE=common` next to their FIXED twins). Until then the common prove-diff
reports the twin as NEW.

## Q-U2-5 — 2026-12-03 — U2 review round 1 (U2-R1-001): what does ingress do with an OS or environment value longer than MAX_INPUT_LENGTH?

Context. `Aclida.CLI.Commands.Root_Command.Run` (OS argv, libs/cli/src/aclida-cli-commands-root_command.adb:9267) passes each
`OS_Args.Argument (I)` through `Aclida.CLI.Text_Seam.To_UTF_8_Text`, whose precondition is
`Length (Item) <= Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH` (715,827,882 octets). The completion cursor reads
`String_Types.Environment.Get_Env (Cword_Name)` through the same seam (root_command.adb:9815). Neither call site has a length
check, and the public `Run` has no precondition (root_command.ads), so the precondition is not established there: with
assertions enabled (-gnata, both profiles) an oversized value raises a precondition failure. root_command.adb is not
SPARK-analysed (no `SPARK_Mode`; it is absent from the proof log), so the proof does not see the gap; the runtime check does.

What is specified. The U0 design (workflow/utf8-string-type/u0-design.md, row "Seams", line 40): a seam whose length is not
bounded by its own precondition "tests `Value'Length <= MAX_INPUT_LENGTH` once and reports a validation failure above it (a
length limit, not an encoding rejection)". U0 implements that at the value seams
(libs/cli/src/aclida-cli-arguments.adb:331, aclida-cli-types-constrained-strings.adb:1459): `Outcome :=
Validation_Failure (To_String_Type ("argument value exceeds the length limit"))`. No U0 text specifies the behaviour at `Run`
(there is no argument and no validation outcome yet when the OS value is read), nor for the completion cursor. The cursor rule
exists: "An unparsable or negative value keeps the default cursor (ADR-0041: a rejected value is a result)".
Linux limits one argv or environment string to MAX_ARG_STRLEN = 131,072 octets (u0-design.md, row "Seams"), so the case is
unreachable on Linux; other platforms are not analysed.

Options.
  (a) At `Run`: a value longer than MAX_INPUT_LENGTH rejects the run before parsing, with the usage exit code and the message
      "argument value exceeds the length limit" (the U0 text) on the diagnostic channel. At the cursor: an oversized value keeps
      the default cursor, as an unparsable one does. Consequence: a new documented exit path in `Run`; no change to the public
      signature; a test per path; the cost is small. Reversible.
  (b) As (a), but a dedicated ingress diagnostic code (for example `argument-too-long`) in the catalogue of codes, instead of
      the reused usage exit code. Consequence: a new code to document and translate; reversible.
  (c) Make the OS boundary the producer of a bound: state the platform cap (131,072 octets, MAX_ARG_STRLEN) as the precondition
      of `Run`'s OS path and check it once at `OS_Args.Argument` with (a)'s behaviour. Consequence: platform-specific contract;
      the proof still needs the check; reversible.

Effect of no answer. The code keeps the runtime precondition failure for an OS or environment value longer than
MAX_INPUT_LENGTH (unreachable on Linux, reachable elsewhere). The seam comment is corrected to say so, and the finding stays
open. No test of the oversized path is added (there is no specified result to assert).

Recommendation: (a). It reuses the U0 text and the ADR-0041 rule for the cursor, and adds no new code.

A-U2-5 — 2026-12-03 — U2 orchestrator (application of recorded rules, revisable by the human through the parent):
option (a). It extends the U0 seam rule (u0-design.md:40: test the length once, report a validation failure above
MAX_INPUT_LENGTH, with the U0 message "argument value exceeds the length limit") to the `Run` OS-argv ingress: the run is
rejected before parsing, with the usage exit code and that message on the diagnostic channel. The completion cursor
applies ADR-0041: an oversized value keeps the default cursor, as an unparsable one does. No new diagnostic code, no
public signature change. Each path gets a test (via a small decision helper when a real oversized value is infeasible).

Orchestrator ruling on the A-U2-5 implementation — 2026-12-03: `Aclida.CLI.Ingress.Argv_Limit =
Aclida.Conversion.MAX_INPUT_LENGTH / 3` (a few octets below `Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH`) is accepted:
it is the composed bound (an ingress value of Argv_Limit octets becomes at most 3 x Argv_Limit octets after U+FFFD
substitution, which every Conversion entry point accepts), not an arbitrary cap. The glue of Run (OS argv) and of the
completion cursor is covered by build only (the OS argv and environment cannot be injected); the decision, the
rejection emission and the cursor outcome are tested with a small limit.

## Human answers to the U2 questions — 2026-12-03 — human ("je valide tes propositions"), relayed by parent fc402795

A-U2-Q1 (Q-U2-2) — option A CONFIRMED: per-entry-point length preconditions callers prove (MAX_INPUT_LENGTH =
Natural'Last − MAX_FRAME_LENGTH; shortcut Append precondition; etc.). A-U2-4 and A-U2-5 accepted as they stand.

A-U2-Q2 (Q-U2-3) — option A: both explicit-argv `Run` overloads take a vector of NATIVE BYTES (no UTF-8 predicate)
instead of String_Vectors; text derived through the same ingress code as the process path; restore the original
raw-byte assertions (e.g. C3 28 → text "�(", raw C3 28); update every caller (tests, examples,
docs/guide/reference/api-command.md, CHANGELOG). Public signature change approved. Implemented in U2, then a delta
Terra review and a new full closing gate + ci-local-fast on the final commit.

A-U2-Q3 (U2-R3-001, the very long malformed message) — option A CONFIRMED with the fixed text as worded
("Original diagnostic omitted: malformed UTF-8 in a message above the conversion limit.").

A-U2-baseline — the human approves the wording-only swap in tools/proof_baseline/common.txt via
`gmake prove-baseline-update`, on the condition that the committed baseline diff shows ONLY that swap (+ removed
entries if any); the exact diff goes into the ready-to-merge report. (Supersedes the hold of the "Amendment to the
float ruling" above.)

A-U2-baseline-style — 2026-12-03 — human, relayed by parent fc402795: YES — the same float wording swap may be applied
to tools/proof_baseline/style.txt, under the same condition as common.txt (via gmake prove-baseline-update; the
committed diff shows ONLY the wording swaps of those float-overflow checks plus removed entries; exact diff in the
ready-to-merge report). Note: the float twin wording varies run to run; a prove_diff.sh normalisation of prover-status
suffixes goes to the tooling backlog lot (parent tracks it).

## A-U2-6

A-U2-6 — 2026-12-04 — parent fc402795 (application of the human's standing rule "SPARK way: no defensive code"; the human is informed and may revise): option A, delete the unreachable guard at aclida-utf_8-validation.adb:121-124; behaviour unchanged (proved), coverage of validation.adb 2 → 0; alternatives rejected: (B) pragma Assert, (C) keep as known coverage residual.

## A-U2-7
A-U2-7 — 2026-12-04 — human, relayed by parent fc402795: option A. One more docs-only fix adds the missing qualifier ("and the part of the argv element before the value is ASCII") to the 6 passages (CHANGELOG.md:14, ADR-0045 §4, api-command.md:69, comments root_command.ads:1876, native_vectors.ads:17, constrained-strings.ads:911), or replaces them by one sentence pointing to the full rule (directly bound from one argv element AND ASCII prefix AND decoded text matches → octets received; otherwise UTF-8 of the decoded text, invalid → U+FFFD), with the examples `--name=`+C3 28 → C3 28 and `--nàme=`+C3 28 / via shortcut → EF BF BD 28; every other passage stating the raw rule is aligned. Then one fresh review round limited to that commit, then the closing gate. Option C (a non-ASCII prefix also keeps the octets) is deferred to U3 (raw octets everywhere).

## A-U2-8
A-U2-8 — 2026-12-04 — human, relayed by parent fc402795: option A. One last docs-only fix BY DEFINITION, with the orchestrator's exhaustive list: the full rule is stated ONLY in the Get_Raw_Value spec comment, ADR-0045 §4 and api-command.md; every other passage (ADR-0045:31-32 and :253-255, arguments.ads:814-817, raw_argv_demo_handler.ads:10, constrained-strings.ads:909/918/922/926, CHANGELOG if it restates the rule) says "the raw value (rule: ADR-0045 §4)" instead of "native octets/byte-exact"; storage-level comments say "the raw octets the ingress stored". The exhaustive grep is re-run after the fix and attached. Then ONE fresh review round, given the grep and the list, told it is exhaustive and that only contradictions of the rule (or a passage restating the rule outside the 3 definition sites) are findings. On SHIPS: closing gate, ci-local-fast, ready-to-merge report. If that round still says DO NOT SHIP, back to the human with the exact finding before anything else.

## A-U2-9
A-U2-9 — 2026-12-04 — human, relayed by parent fc402795: option A. Apply exactly the review round 8 fix at libs/cli/src/aclida-cli-types-constrained-strings.ads:909 ("as its native octets, before UTF-8 replacement" → "as its raw value", keeping the full conditional rule after it), one signed-off commit, verified by the orchestrator with a diff check (comment-only, 1 line); then the closing gate directly on the final head WITHOUT another review round (round 8's classification of the 77 grep hits covers every other passage), then ci-local-fast on the VPS, then the ready-to-merge report (exact baseline diffs for common.txt and style.txt, the list of new public preconditions/types/signatures, every human decision A-U2-*).
