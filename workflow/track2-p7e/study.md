# KI-048 P7e — design-out study (revision 4)

Status: DRAFT 5, revision round 5 (Terra r5: P1 one sub-command version rule everywhere, a user declaration visible at that level, inheritance included, else an unknown option, in llr_8_parse.15 / .41 and now llr_1_cmd.58 too, §C.1.1; P2 the BBT scenarios, alire.toml comments and CHANGELOG added to §C.1.2 with the grep commands used). Round 4 (Terra r4: P1 the llr_8_parse.15 / .41 amendment for D-h with exact text, §C.1.1; P2 the repo-wide version-expectation inventory, §C.1.2; adversarial pass: CHANGELOG, public reference, ADR and migration-map duties per lot, §E gate 8, Permissive / bundled / root-level version cases). Round 2 (Terra r2): hook registry redesign, golden inventory. Study only: no production code, no tests, no baseline change.
Base: `main` 696d601b. `libs/cli/src` unchanged since 3ded8c76 (`git diff 3ded8c76 HEAD -- libs/cli/src` is empty), so the P7d line numbers are valid at HEAD unless marked [inv].

Evidence tags:
- **[HEAD]** read or grepped in this worktree, or in the current gnatcov XML.
- **[inv]** carried from `workflow/track2-p7d/*.md` (P7d inventory, measured before L1/L2). Re-check in the sub-lot that touches the row.
- **[SKETCH]** a design direction whose exact form is fixed in the named sub-lot (the code was not yet read line by line for that row).
- **[HUMAN]** a decision already taken by the human; not reopened here.

Method: Serena resolves Ada symbols (`find_symbol`) but `find_referencing_symbols` returns nothing for Ada names; caller lists come from `grep -rn` over `libs/`, `docs/`, `requirements/` (text match; the `Hook_Entry` / `Hook_Vectors` lists of §B.2.1 are exhaustive for those trees, `existing/`, `obj/`, `lib/` and `reports/` excluded). The framework sources cited below live in `existing/frameworks/`, which is not under git and absent from this worktree; they were read in the main checkout.

---

## 0. Decisions (human), folded from the orchestrator notes

Source notes (deleted from the tree; content kept here): `workflow/track2-p7e/p7d-decisions.md`, `workflow/track2-p7e/p7c-unreachable-candidates.md`.

### 0.1 Scope [HUMAN]

| Date | Decision | Consequence here |
|---|---|---|
| 2026-11-22 | root_command tests: cover Track 3 code first until clearly under baseline 430; the rest is debt toward 95 %. | P7d-2 sub-lots, not P7e. Root is at 406 [HEAD], under 430. |
| 2026-11-22 | ALL unreachable code goes to production lot **P7e design-out** (Pre / not null / subtype / proved invariant). No Xcov for design-out rows. `prove-diff` NEW 0. Ratchet after P7d and after P7e. | §B. The only Xcov path left is the `when others` one below. |
| 2026-11-22 | `when others` in root_command: delete where the guarded code is SPARK On; in Off parts keep one re-raise wrapper at the boundary + Xcov exemption, submitted block by block. | §B.5. **Count:** 8 `when others` in root_command.adb at HEAD (3172, 4118, 5073, 6767, 8659, 8813, 8963, 9037) [HEAD]. "26" in the notes counted coverage rows. Root_command is outside SPARK (§A.5), so every handler is an Off-part case. |
| 2026-11-22 | Reachable without LLR: write LLR then tests. | Done for typed 49-51 and Get_Engine, Options_Format_Config, Get_Path_String (P7d-L1/L2, 696d601b). Exec 404 open (§B.3 note). |
| 2026-11-22 | `Add_Dump_Hook` gets Pre (No_Command or id ≤ Command_Count). `Is_Global_Hook_Registered`: `not null` parameter. Empty translation → gettext rule (fallback to default) applied once at the Off boundary, drop the 4 guards in hooks.adb, amend llr_16_i18n.3. Hook_Procedure already `not null` (hooks.adb:456-459 C3 redundant). typed_constraints 322: option involved EVEN WHEN ABSENT. | §B.1 r17, §B.2, §C D-i, §D. The Pre on `Add_Dump_Hook` is decided; it is not a question. |
| 2026-11-22 | Boolean typed positionals/options: feature lot placed WITH plan lot 3, before KI-045. The Boolean `Accepted_Values` arm of serialization stays counted until then. | Answered. Recorded in §B.1 r2 note; not a question. |
| 2026-11-23 | llr_20_shell.23 amended; llr_3_hooks.18 clarified. | Nothing for P7e. |
| 2026-11-23 | Deprecated positional warns "argument '<name>' is deprecated" (extend llr_15_diagnostics.12; msgid fixed in P7e; test). Version request is ROOT ONLY: sub `-V` / `--version` = unknown option unless user-defined (LLR + test; align code in P7e); "user-defined" means a user declaration visible at that level, inheritance included (§C.1.1). `llr_1_cmd.58` records the same decision with the date 2026-11-22; §C.1.1 cites both. `--version` output LLR → LLR lot. Dead `Character'Val(0)` help-short guard → P7e. | D-g, D-h, §B.4. |
| 2026-11-23 | Span decisions (llr_15_diagnostics.7). | §C D-c, D-d, D-e. |
| 2026-11-23 | Q1-Q5 of the P7d-2g/2k/L2 review dispositioned (Q1 → D-j, Q2 → D-k, Q3 → D-e, Q4 → llr_1_cmd.58 `approved` until D-h, Q5 → D-l). | §C. |

### 0.2 Defect register D-a … D-l [HUMAN]

| ID | Defect | Disposition |
|---|---|---|
| D-a | Finalizer error numbered after a handler-chosen exit 4 → run exits 2. | Keep code 4. |
| D-b | Recorded diagnostic lost when On_Post_Parse raises or rejects after a recorded binding error (and a hook rejection after a recorded failure). | Write `<recorded>; <rejection>`. |
| D-c | Primary span by rule order, not command-line order (several forbidden / several requirers). | Amend llr_15_diagnostics.7; sort by position. |
| D-d | Value rule + `With_Message` + missing argument: insertion must be primary, value secondary. | Fix code. |
| D-e | Value-condition rule with no target says "the combination of … is not allowed"; must state the condition first. Bare conditional `Fail` wording folds here. | Fix code. |
| D-f | `help <unknown>` writes the unknown-target error before an earlier-recorded hook warning. | Recorded order (llr_7_exit_codes.19). |
| D-g | Deprecated positional says "option". | msgid → "argument" (.pot). |
| D-h | `--version` / `-V` answered at every level, not only at the root. | Root only. llr_1_cmd.58 stays `approved` (not implemented) until fixed. Test plan §C. |
| D-i | Absent option not named as involved (typed_constraints). | Behaviour + LLR amendment. |
| D-j | Root may be `Mode_Topic`. | Run-time contract on `Set_Mode` (Pre; root cannot be topic). |
| D-k | Empty first word after a command with sub-commands gets no diagnostic. | `unknown command ''` usage error. Dash-leading stays an option. |
| D-l | `Get_Engine` returns the engine by value (handler attached to a copy). | Removed from the public API. |

---

## A. Current violation inventory (HEAD)

### A.0 Gate

`gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` then `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` at HEAD 696d601b [HEAD]. **Red**, for two regressions only:

| File | Baseline | HEAD | Gate |
|---|---|---|---|
| `aclida-cli-execution_machine.adb` | absent (0) | 2 | regression 0 → 2 |
| `aclida-cli-execution_machine.ads` | absent (0) | 2 | regression 0 → 2 |
| `aclida-cli-command-serialization.adb` | 105 | 25 | ratchet improvement |
| `aclida-cli-commands-root_command.adb` | 430 | 406 (XML count) | ratchet improvement |
| `aclida-cli-hooks.adb` | 13 | 11 | ratchet improvement |
| `aclida-cli-hooks.ads` | 4 | 4 (all at line 293, `Hooks_Equal`) | at baseline |
| `aclida-cli-validation-typed_constraints.adb` | 24 | 0 | ratchet improvement |
| `aclida-cli-i18n-call_sites.adb` | 0 | 0 | closed |

Green needs the four execution_machine rows designed out. The rest are ratchet improvements, but P7e takes them too (the decision says P7e covers every unreachable row).

Raw extraction: `/tmp/p7e/current-viol.tsv` (not committed), produced by `/tmp/p7e/viol.py` over `reports/coverage/xml`.

### A.1 execution_machine (4 rows, the regressions)

| Row | Kind | Snippet [HEAD] | Family | Section |
|---|---|---|---|---|
| .adb 65 | DECISION, FALSE never | `Status.Message_Recorded := Status.Message_Recorded or else Text_Present;` in `Apply_Record_Failure` (`:51-72`) | F3a | §B.3 r1 |
| .adb 233 | STATEMENT not executed | `Emit_Hooks (Run, Point_Pre_Handler, Act);` (arm `Stage_Pre_Hooks` of `Next`, `:232-233`) | F3b | §B.3 r2 |
| .ads 241 | DECISION, FALSE never | `(for all F in Frame_Index => (if F < Run.Entered then Run.Consumed (F)))` in `Well_Formed` (`.ads:238-`) | F3c | §B.3 r3 |
| .ads 243 | DECISION, FALSE never | `(if Run.Raised then Run.Raised_By in 1 .. Run.Entered else Run.Raised_By = 0)` in `Well_Formed` | F3c | §B.3 r3 |

Unit SPARK status [HEAD]: `aclida-cli-execution_machine.ads:49` "SPARK_Mode On throughout"; body `.adb:9` `with SPARK_Mode => On`. So the machine is SPARK On, and its contracts are **proof-backed** where all callers are inside the unit (see §B.3).

### A.2 command-serialization (25 rows, all in a SPARK Off unit)

Unit SPARK status [HEAD]: body `aclida-cli-command-serialization.adb:83` `with SPARK_Mode => Off`; spec `aclida-cli-command-serialization.ads:140` `pragma SPARK_Mode (Off)`. Neither GNATprove evidence nor an AoRTE claim exists for this unit.

| Line | Kind | Family |
|---|---|---|
| 184, 192 | outcome FALSE never; not executed (`Put_U (16#FFFD#)`) | r1 |
| 377 | outcome FALSE never (`if not Provider_Raised`) | r3 |
| 525 | MC/DC (`First <= Stored_Length and then ... = '-'`) | r4 |
| 657 (×2) | MC/DC (`Steps <= Cmd.Max_Path_Depth`) | r5 |
| 909 | MC/DC (`Len < Reversed'Last`) | r2 |
| 1017, 1031, 1040, 1045, 1360, 1902 | MC/DC / FALSE never (kind, float, enum, image, flag default, role) | r2 |
| 1555, 1556, 1557 | outcome TRUE never (`if Handle = null`) and its arm | r11 |
| 1621, 1631, 1634, 1646 | FALSE never (`Node.Args` / `Value_Count >= 1 / >= 2`) | r12 |
| 1665 | FALSE never (`Child < Index`) | r13 |
| 2020 | MC/DC (`not Visited (Child)`) | r15 |
| 2252, 2265 | FALSE never (`Provider /= null`) | r16 |
| 2310 | FALSE never (`Natural (H.Command_Id) <= Cmd.Command_Count`) | r17 |

Family count: 25 rows, the same set as the P7c candidates. The Boolean `Accepted_Values` arm is covered now and stays counted until the Boolean lot (§0.1).

### A.3 hooks (11 rows adb + 4 rows ads)

| Line (adb) | Kind | Snippet [HEAD] | Family |
|---|---|---|---|
| 350 | DECISION TRUE never | `and then Legacy_Post_Hook_Handle.Is_Null (E.Legacy_Post)` (three-null skip, `:348-353`) | F2a |
| 352 | STATEMENT not executed | `goto Continue;` (same skip) | F2a |
| 382, 393, 407, 417 | DECISION TRUE never | `if Length (Error_Msg) = 0 then` (four guards) | F2b |
| 383, 394, 408, 418 | STATEMENT not executed | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | F2b |
| 459 | MC/DC | `and then E.Hook = Handle` (the `not Is_Null (E.Hook)` clause is at 458) | F2c |

hooks.ads: 4 rows, all MC/DC at line 293 (`Hooks_Equal`, `Left.Legacy_Post = Right.Legacy_Post` clause) [HEAD]. These are at the baseline. `Hooks_Equal` has no caller in production code (no `Contains` / `Find` / `=` on a `Hook_Vector` anywhere in `libs/`, §B.2.1); the registry encapsulation of §B.2.1 removes the function, so the four rows disappear by construction.

Hooks SPARK status [HEAD]: `aclida-cli-hooks.ads` SPARK On (`:83`). Off subprograms in the body: `Invoke_Hook_Entry` (`adb:148-157`, `SPARK_Mode => Off` at 156), `Default_Hook_Error_Message` (`adb:242-243`), `Raised_Hook_Message` (`adb:260-262`).

### A.4 typed_constraints (0 rows)

No non-exempted violation at HEAD [HEAD]. The P7d-L1 tests closed 49-51. Row 322 (`if Is_Present (Self.Option_Ref) then Cond_If.Add`, range condition) and row 308 (the same guard in the comparison condition) are **behaviour** (D-i, §C), not coverage rows now. The unit's header says "SPARK Status: N/A" (`.ads:45`).

### A.5 root_command (406 rows at HEAD; families from P7d)

Unit SPARK status [HEAD, fact]: **outside SPARK**. Neither `aclida-cli-commands-root_command.ads` nor `.adb` has a `SPARK_Mode` aspect or pragma; no project configuration pragma enables SPARK for it (`aclida_cli.gpr` has no SPARK configuration); `docs/proof/boundaries.md:153-159` (B-OCC-1) states "Aclida.CLI.Commands.Root_Command is outside SPARK (no `SPARK_Mode => On` in its spec or body)".

Consequences:
- Every root_command handler, guard and null-check is **Off-boundary work**. No Pre in root_command is proof-backed; each is a run-time contract (checked under `-gnata`), see §B.4.
- Whether root_command enters SPARK is a Track 3 question, not P7e: `docs/plans/2026-11-22-road-to-1.0.0.md` T3-4 (final proof scope and Off boundaries "minimal and justified") and T3-1 (remaining unproved checks of `cli`). Out of scope here.

Families (P7d inventory counts, U from P7d-1 [inv]; re-classify at HEAD in P7e-0):

| Family | Lines | U (inv) | Section |
|---|---|---|---|
| F5a `when others` handlers | 3172, 4118, 5073, 6767, 8659, 8813, 8963, 9037 [HEAD] | in defect rows | §B.5 |
| F5b `Current_Root = null` | 1187, 1205, 1229, 2715, 2796, 2939, 4064, 4182 [HEAD]; 9622-9624 [inv] | ~13 | §B.4 |
| F5c provider null | 2677, 2832-2834, 2891-2893 [inv] | 8 | §B.4 |
| F5d capacity (silent drop) | 1655, 1665, 1676, 1845, 1856, 1868 [HEAD] (guards); arms 1653-1683, 1843-1875 | 12 | §B.4, Q1 |
| F5e registry / ownership guards | 1352, 1732, 1750, 1762, 1948, 1983, 2594, 3834, 3874, 3910, 4150, 4180, 4317, 4399, 4463, 4518, 5014, 5118, 5323, 5428, 5522, 5624, 5819, 8118, 9643, 9716, 9727, 9793 [inv] | ~45 (total) | §B.4 (per row in P7e-0) |
| F5f Example_At `raise Program_Error` | 2464 [HEAD] | 1 | §B.4 |
| F5g spellings | 3546, 3645 [inv] | 5 | §B.4 |
| F5h `Emit_Hook_Rejection` empty text | 770 [HEAD] (inv 768) | 1 | §C |
| F5i Set_Options_Format_Config raise | 3470 [HEAD] | (covered by a test) | §D |
| F5j remaining R rows | everywhere else | — | P7d debt, not P7e |

The P7d split was U 131 of 501, R 370. At HEAD, 406 rows are non-exempted: the R rows still owed by P7d tests, plus the U rows. The U subset at HEAD is measured in P7e-0.

---

## B. Design-out per family

Rules for this section (from the human rules and the Terra r1 review):
- A **proof-backed** contract is one GNATprove discharges: only in SPARK On code, with every caller inside SPARK On code.
- A **run-time contract** is a Pre/Post checked under `-gnata`. It is not proof-backed and gives no AoRTE claim. Every retained run-time contract needs a **public-path test** that drives the contract through the public API (the over-claim rule). **Fact [HEAD]:** `libs/cli/aclida_cli.gpr:75` and `:78` put `-gnata` in the Default_Switches of **both** coverage modes and `Build_Mode` (declared at `:53-54`) is never read, so contracts are checked in every build of the crate, release included; only a client that forces `-gnatp` or an `Assertion_Policy` removes them (Q7).
- In an **Off unit** a `Pre` that replaces a guard moves a check, it does not remove an assumption: it is acceptable only where the guarded operation is itself checked by the language when the contract is off (an index or range check) or where the contract is stated in the public API. A `Pre` whose only effect would be an unchecked read or write when contracts are off is not a design-out (see r4).
- No Xcov alternative is offered for a design-out row. The only exemption left is the `when others` one (§B.5), decided block by block by the human.

### B.1 command-serialization (F1, 25 rows, unit SPARK Off)

The whole unit is SPARK Off (§A.2). Every Pre here is a **run-time contract (checked under `-gnata` only)**. Type-level changes (not null, subtype, a dropped term) carry no contract at all and are preferred.

| # | Rows | Construct | Kind | Public-path test | Notes |
|---|---|---|---|---|---|
| r1 | 184, 192 | Code-point range: `Conversion_Boundary.To_Wide` (SPARK Off, adb boundary) returns scalars only. Subtype `Code_Point is Wide_Wide_Character` or a Post on the boundary function; drop the `Cp > 16#10FFFF#` branch and the `Put_U (16#FFFD#)` arm. | type-level | Serialization of a value through the public dump: the replacement character arm disappears; the existing dump test covers the rest. | Confirm the boundary's Post form in P7e-1 (boundary is SPARK Off). |
| r2 | 909, 1017, 1031, 1040, 1045, 1360, 1902 | Drop the terms the type makes true or false: `Len < Reversed'Last` (buffer sized for `Integer'Width`, `Reversed : String (1 .. 11)`); `Kind_Untyped or else Kind_Flag` (flags never reach `Emit_Type_Info`: split the call); float digits / enum values non-empty (invariants of the construction); `V.Image` non-empty (set from `V'Image`); flag default non-empty (flags are always "true" or "false"); `R.Role /= No_Role` (`Add_Builtin_Command` never stores `No_Role`). | type-level | none (dead terms) | The **Boolean `Accepted_Values` arm** is not in this list and stays counted until the Boolean lot (decision 2026-11-22). |
| r11 | 1555-1557 | Rule-reference handle non-null: the rule field is `not null` (`Argument_Access` is never null in a rule). Removes the `if Handle = null` arm. | type-level | the rule-reference dump (existing) | Constructors of rule references must pass a non-null handle: a compile-time check of the aggregate. |
| r12 | 1621, 1631, 1634, 1646 | Rule_Node arity: a variant `Rule_Node` by kind (Node carries exactly the arguments its kind needs), so `Value_Count >= 1 / >= 2` is true by kind. | type-level | the rule dump for each kind (existing) | Variant rewrite touches every Rule_Node builder; keep it in P7e-1 only if the builders are few (check). |
| r16 | 2252, 2265 | `Provider /= null`: the feed component is `not null` and set once by `Register_Builtin_Shortcut_Command`. | type-level | shortcut provider registration (existing) | The Off boundary of the feed stays Off. |
| r3 | 377 | `if not Provider_Raised` in `Note_Raise`: Pre `not Provider_Raised` replaces the branch (no decision left). Callers return early after a raise. | run-time contract | `Run` with a provider that raises, then a second note: the public path must take the early return that the Pre relies on. | Contract checked under `-gnata` only. |
| r4 | 525 | Holder placeholder: `while First <= Stored_Length and then Element (Upper_Name, First) = '-'` (the first term is the bound of the scan). A Pre on the holder alone would leave an unchecked read when contracts are off, which the Off-unit rule above forbids. The exclusion of an all-dash name must sit where a name is accepted (a Pre on the public `Add_*` of the option or flag name, or the name subtype), and only then is the first term dead. [SKETCH: P7e-2 reads the holder and the `Add_*` entry points; if no public entry can state it, r4 returns to the human as a question instead of shipping a Pre on the holder.] | run-time contract at the public entry | a name made of dashes only, through the public `Add_*` (`Assertion_Error`), plus the existing parse of a normal name. | Not proof-backed (Off unit). |
| r5 | 657 (×2) | Command_Path step cap: the registry's depth is bounded at registration; a Pre on the recursive helper `Steps <= Cmd.Max_Path_Depth`, and the depth bound as a Pre on the registration procedure. [SKETCH] | run-time contract | a command at maximum depth through the public `Run` (the path that walks it). | |
| r13 | 1665 | `Child < Index`: children are appended after their parent by the builders. A Pre on the attach operation (child index greater than parent index). [SKETCH] | run-time contract | a rule tree built through the public builders in order (existing) and the attach Pre by a wrong-order call (checked under `-gnata`). | |
| r15 | 2020 | Cycle guard `not Visited (Child)`: a Pre on command registration (child id greater than parent id), so the registry is acyclic by construction and the `Visited` term disappears. [SKETCH] | run-time contract | registration through the public API in parent-first order (existing) | |
| r17 | 2310 | `Add_Dump_Hook` Pre: `Command_Id = No_Command or else Natural (Command_Id) <= Command_Count` [HUMAN, decided]. | run-time contract | a call with an id past `Command_Count` through the public `Add_Dump_Hook`: `Assertion_Error` under `-gnata` (new test; the existing tests at `aclida_command_serialization_tests.adb:1167-1168` use valid ids). | Public API change (§D). |

Rows covered: 184/192 (r1), 909/1017/1031/1040/1045/1360/1902 (r2), 377 (r3), 525 (r4), 657 (r5), 1555-1557 (r11), 1621-1646 (r12), 1665 (r13), 2020 (r15), 2252/2265 (r16), 2310 (r17).

All cited lines were re-read at HEAD in this revision (each snippet matches the row table of §A.2). The four [SKETCH] rows (r4, r5, r13, r15) and r3 are each subject to the Off-unit rule of the §B preamble: P7e-2 must state, for each, what the language still checks when the contract is off (index / range / loop bound), and returns the row to the human as a question when the answer is "nothing". r15 and r5 are linked: r5's step cap is only dead if r15's acyclic registry holds, so they ship in the same sub-lot.

### B.2 hooks (F2, SPARK On spec and body; three Off subprograms)

**F2a, three-null skip (350, 352).** Removed by closing the hook registry (§B.2.1): no caller can build or append an entry, and the only constructors take non-null hooks. This replaces the first draft, which only made the entry discriminated; that was not a design-out (§B.2.1, "Why the first draft failed").

**F2b, four `Length = 0` guards (382-418).** The gettext rule [HUMAN, 2026-11-22] is applied once at the Off boundary: an empty translation is replaced by the default text. `Default_Hook_Error_Message` (`adb:242-254`, Off) returns the non-empty default, and the four guards and their assignments are dropped. `Rejection_Text` (`adb:287-300`) keeps its own empty test (line 296) because it is reachable and covered. Amend **llr_16_i18n.3** (an empty translation is not a translation: the default text is used). Where the rule lives (Tr_Template or Default_Hook_Error_Message only): Q4.

**F2c, redundant clause (458-459).** `Hook_Procedure` is `not null access` (`hooks.ads:252`), so `Handle = Hook_Handle.Callbacks.To_Handle (Hook)` (`adb:450`) already implies a non-null entry. The clause `not Is_Null (E.Hook)` (`adb:458`) is dropped; with the discriminated private entry it is replaced by the kind test `E.Kind = Named_Hook` (a variant access needs it; §B.2.1).

#### B.2.1 The hook registry: private vector, private discriminated entry

**Why the first draft failed (Terra r2, P1).** A discriminated `Hook_Entry` whose payloads are the nullable `Hook_Handle.Handle` / legacy handles does not make the empty entry unconstructible: `Hook_Handle.No_Handle` is a public constant (`hook_handle.ads:45`), and `Hook_Entry`, `Hook_Vectors` (`Append`, `Insert`, `Replace_Element`) and `Hook_Vector` are all public (`hooks.ads:268-298`). So at HEAD a caller can append an all-null entry, and the skip (`adb:348-353`) is **reachable through the public API**, not unreachable: P7d judged it unreachable by reading only the three constructors. Removing the skip without closing the API would turn a legal malformed entry into a null call (`Callbacks.Invoke` has `Pre => not Is_Null (Item)`, `hook_handle-callbacks.ads`, and its caller `Invoke_Hook_Entry` is Off).

**Options considered.**

| Option | Verdict |
|---|---|
| N: genuinely non-null payload types (a `not null access` full view for the entry's handles) | Not viable. `SPARK.Containers.Formal.Vectors` needs a definite `Element_Type` and default-initialises its storage array; a null-excluding component with no default breaks that (compile warning, `Constraint_Error` at elaboration) [SKETCH, expected; the step-0 spike of P7e-4a confirms]. A sentinel no-op handle as the default is rejected: it hides a malformed entry as a silent no-op, and its body would be a new never-executed statement. |
| E: close the registry (below) | **Chosen.** Type-level: privacy plus constructors-only. |
| E+: E plus a `Type_Invariant` on `Hook_Vector` quantified over every stored entry | Optional proof upgrade, Q8. Proof risk through `Insert`; +1 to 1.5 d. |
| C: keep the public vector and cover the skip with a test that appends an all-null entry | Rejected by the SPARK rule (a guard for a state the framework itself can avoid is defensive code); listed in Q8 for completeness. |

**Design E.**

1. `Hook_Vector` becomes a **private type** of `Aclida.CLI.Hooks`, capacity fixed at `Max_Total_Hooks` (every use passes `Hks.Max_Total_Hooks` today: `execution.ads:137`, `execution.adb:75`, `aclida_cli_hooks_tests.adb:183`). Its full view, the formal-vector instance `Hook_Vectors` and `Hook_Entry` move to the private part. `Default_Initial_Condition => Hook_Total_Count (Hook_Vector) = 0` [SKETCH: expected to be provable, a default formal vector is empty; the spike confirms, else the aspect is dropped and `Empty_Hook_Vector` is the only way to build one].
2. Public surface (new): `Empty_Hook_Vector`, `Hook_Total_Count (Hooks)`, and `Hook_Summary_At (Hooks, Index)` returning `Hook_Summary` (`Hook_Point`, `Priority`, `Command_Id`: scalars only) with `Pre => Index <= Hook_Total_Count (Hooks)`, for the registry dump. Unchanged: the `Register_*_In_Vector` family, `Execute_Hooks_At_Point`, `Hook_Count_In_Vector`, `Is_Global_Hook_Registered_In_Vector`. Their contracts replace `Hook_Vectors.Length (Hooks)` by `Hook_Total_Count (Hooks)` (`hooks.ads:376, 392, 408, 422`).
3. `Hook_Entry` (private) is discriminated with a default (`Kind : Hook_Kind := Named_Hook`; `Legacy_Pre_Hook` and `Legacy_Post_Hook` the other kinds; literal names differ from the component names). Common: `Command_Id`, `Priority`, `Hook_Point`. Variant: the one handle of the kind. The default discriminant keeps the type definite for the formal vector (RM 3.7) [SKETCH, spike].
4. `Hooks_Equal` is **deleted**; the instance uses the predefined `=` of the record (handles are private types whose predefined equality is the SPARK-legal surface chosen by ADR-0042 layer 2). Nobody calls it: the `"="` of a vector is reached only through `Contains` / `Find` / vector `=`, and none of the three is used on a `Hook_Vector` in `libs/` [HEAD, grep]. The four rows at `hooks.ads:293` disappear. If the spike shows that SPARK rejects the predefined `=`, the lot stops and asks (Q8): the fallback of ADR-0042 (an Off equality helper) would put the four rows back.
5. Constructors: the three `Register_*_In_Vector` bodies are the only code that builds an entry. Their parameters are `not null access` (`Hook_Procedure`, `Legacy_Pre_Run_Hook`, `Legacy_Post_Run_Hook`), and each `To_Handle` gets `Post => not Is_Null (To_Handle'Result)` (`hook_handle-callbacks.ads:49`, `legacy_pre_hook_handle-callbacks.ads:36`, `legacy_post_hook_handle-callbacks.ads:36`). The body of `To_Handle` is Off, so the Post is a **trusted contract of boundary B-CB-1** (`docs/proof/boundaries.md`, hook dispatch extension), checked at run time under `-gnata` (always on in this crate, §B rules). It is recorded there in the same lot, as the register requires. No `Assume`.
6. Nothing else can write the vector: the `Hooks` component of `Execution_Engine` is reached only through the `Register_*` family.

**Why this is a design-out and not a guard in disguise.** After the change no statement tests for, skips, or tolerates an entry without a hook: the state cannot be built by any caller, and the three constructors give a non-null payload of the kind they set. `Invoke_Hook_Entry` becomes `case E.Kind is`, with no `Is_Null` decision left. The one remaining non-null requirement, the `Pre` of `Callbacks.Invoke`, is a contract at an Off call site (`Invoke_Hook_Entry` is Off): it is checked under `-gnata` and is not a proof claim, exactly as today.

**Every user of `Hook_Entry`, `Hook_Vectors`, `Hook_Vector` and `Hooks_Equal` [HEAD, exhaustive grep over `libs/`, `docs/`, `requirements/`; no user in `libs/docgen`, `libs/style`, `libs/reflow`, `libs/layout`, `libs/common`, `libs/aclida_terminal`, any `libs/*/examples`, `docs/guide`]:**

| Unit / file | SPARK mode | Use [HEAD] | Change |
|---|---|---|---|
| `aclida-cli-hooks.ads` | On (`:83`, private part On) | declares `Hook_Entry` (268-278), `Hooks_Equal` (287-293), `Hook_Vectors` (295-296), `Hook_Vector` (298); contracts at 376, 392, 408, 422 use `Hook_Vectors.Length`; `Hook_Count_In_Vector` (500) and `Is_Global_Hook_Registered_In_Vector` (511) take a `Hook_Vector` | items 1-5 above |
| `aclida-cli-hooks.adb` | On, except `Invoke_Hook_Entry` (156), `Default_Hook_Error_Message` (242-243), `Raised_Hook_Message` (260-262) | `Insert_Hook_Entry` (42-70), the three registrations (80-86, 105-111, 123-129), `Invoke_Hook_Entry` (148-200), `Execute_Hooks_At_Point` (329-357 loop; skip 348-353), `Hook_Count_In_Vector` (438-439), `Is_Global_Hook_Registered_In_Vector` (452-460) | vector ops go through the private full view (`Hooks.Items`); aggregates get the discriminant; `Invoke_Hook_Entry` becomes `case E.Kind`; skip deleted; line 458 replaced by `E.Kind = Named_Hook` |
| `aclida-cli-execution.ads` | On (`:24`) | `Hooks : Hks.Hook_Vector (Hks.Max_Total_Hooks)` (137); `Total_Hook_Count` uses `Hks.Hook_Vectors.Length` (258) | component `Hooks : Hks.Hook_Vector`; `Total_Hook_Count` is `Hks.Hook_Total_Count (Engine.Hooks)` |
| `aclida-cli-execution.adb` | On (`:16`; `Create_Engine` On) | `Hooks => Hks.Hook_Vectors.Empty_Vector (Hks.Max_Total_Hooks)` (75) | `Hooks => Hks.Empty_Hook_Vector` |
| `aclida-cli-commands-root_command.adb` | **Off** (no `SPARK_Mode`, §A.5) | `Total_Hook_Count` (1575, `Hook_Vectors.Length`); the registry dump (9732-9736: `Hook_Vectors.Element`, reads `Hook_Point`, `Priority`, `Command_Id`); passes `Engine.Hooks` to `Register_*` and `Execute_Hooks_At_Point` (1550, 1561, 6998, 7220, 7244, 7682, 7846), unchanged by privacy | 1575 uses `Hks.Hook_Total_Count`; 9732-9736 use `Hook_Summary_At` (the `Pre` is a run-time contract from an Off caller; the loop bound already guarantees it) |
| `aclida-cli-command-serialization.ads/adb` | Off | `Add_Dump_Hook (Input, Point, Priority, Command_Id)` and `Hook_Feed_Entry` carry scalars | none |
| `aclida-cli-hook_handle.ads` (11), `legacy_pre_hook_handle.ads` (11), `legacy_post_hook_handle.ads` (11) | On spec, Off private part | header comment "(Hook_Entry)" | comment only |
| `aclida_cli_hooks_tests.adb` / `.ads` | not SPARK (tests) | `Create_Test_Hook_Vector` (183, `Hook_Vectors.Empty_Vector`); `Test_Hooks_Equal_Compares_Access_Field` (1106-1143, builds four `Hook_Entry` aggregates; registered at 2709; spec `.ads:243`; comments `.ads:30, 240-245`); `Hook_Vectors.Length` (1152, 1155) | `Create_Test_Hook_Vector` is `Hks.Empty_Hook_Vector`; the equality test is **removed** (see tests below); `Hook_Total_Count` for 1152, 1155; comments updated |
| `spikes/s1-middleware-next/src/s1_engine.ads/adb` | not built by any gate | its own, unrelated `Hook_Entry` | none |

**Requirements and docs touched.**
- `llr_3_hooks.15` (`requirements/llr/llr_3_hooks.yaml:453-476`) states the full-payload equality of the public bounded vector (`Contains` / `Find`). That public surface goes away: **rewrite** it as the registry rule ("a hook registration entry is built only by the registration subprograms, from a non-null hook; the registry is not exposed") with `meta.decision` citing the human rule of 2026-11-22 and this study. The observable behaviour it protected (two different procedures at the same priority, command and point stay distinct) keeps its tests (below).
- `llr_3_hooks.17` (`:525-549`): drop `Aclida.CLI.Hooks.Hooks_Equal` from `implemented_by`; the text "inside the full-payload equality of requirement 15" becomes "in the registry entry". `@covers` tags of the removed test (`llr_3_hooks.15 llr_3_hooks.17`) move to the tests below.
- `docs/features.md:219-221` (the changelog note on `Hooks_Equal` and `Contains` / `Find`): replace by one line saying the registry is private; `docs/tech-specs/hook-points.md:28, 116-141, 318` (public `Hook_Entry`, `Hooks_Equal`, the "access type field is allowed" row): rewrite; `docs/proof/boundaries.md` B-CB-1 hook extension: add the `To_Handle` Post line (item 5); `docs/adr/0042-callback-carriers-documented-off-boundary.md` (layer-2 hooks bullet, `:245`): dated amendment (registry closed, `Hooks_Equal` retired). `docs/requirements-migration-map.md:959, 961` is generated by `gmake migration-check`: regenerate, do not hand-edit. `docs/plans/studies/carrier-options-2026-11.md` and `workflow/track2-review-campaign/*` are historical: leave.

**Tests.** `Test_Hooks_Equal_Compares_Access_Field` (tags `llr_3_hooks.15 llr_3_hooks.17`) cannot survive: the type is private. Its claim is observable through the public API and two existing tests already assert it with two distinct procedures: `Test_Hook_Registration_Order_Tiebreaking` (`:797`, `Priority_One_Hook` and `Priority_Ten_Hook` at the same point, command and priority both run, in registration order) and `Test_Global_Registration_Needs_Point_And_Unscoped` (`:2368`, `Continue_Hook` registered, `Continue_Hook_2` not reported). The lot moves the `@covers llr_3_hooks.15` tag (rewritten LLR) to them. **New test:** a legacy pre entry registered globally at `On_Pre_Handler` is not reported by `Is_Global_Hook_Registered_In_Vector` for a named hook (the `E.Kind = Named_Hook` decision of `adb:458`: its MC/DC pair needs a same-point, global, non-named entry). Coverage: the four `hooks.ads:293` rows and rows 350 / 352 go to zero; `adb:458-459` closes with the existing and the new test.

**Proof.** Spec On, body On except the three Off subprograms. New proof obligations: discriminant checks on each variant access (dominated by `case E.Kind` or `E.Kind = Named_Hook`), the `Pre` of `Hook_Summary_At` at its call sites (none in SPARK: the only caller is Off), and the `Default_Initial_Condition`. `Execution_Engine` (On) now holds a private-typed component: `Create_Engine`'s `Post` is unchanged. prove-diff NEW 0; any NEW unproved check is a human decision, not a silent baseline update.

### B.3 execution_machine (F3, 4 rows, SPARK On)

Caller map [HEAD, grep]:
- `Record_Raised` is called only inside the unit: `.adb:270, 295, 336, 483, 511`. `Apply_Record_Failure` only from `Record_Raised` (`.adb:87`). So a Pre on these two is **proof-backed** (SPARK On callers).
- `Start`, `Next`, `Chain_Next`, `Report_Predicate`, `Report_Hooks` are the public surface. Their callers are the Off callback package `Aclida.CLI.Middleware_Chain.Callbacks` (body `SPARK_Mode => Off`, `aclida-cli-middleware_chain-callbacks.adb:20`): `Drive_Next` (`:85`), `Drive_Chain_Next` (`:94`), `Report_Predicate` (`:127`), `Report_Hooks` (`:136`); and `execution.adb:696` (`Mach.Start`) through `Drive_Next` (`execution.adb:704`). So a Pre on these is a **run-time contract** from the Off side (checked under `-gnata`), not proof-backed.
- No Off caller writes a machine field: grep of `execution.adb`, `middleware_chain-callbacks.adb` and `context-observation.adb` for `.Wait :=`, `.Stage :=`, `.Predicate_Total :=`, `.Predicate_Done :=` is empty [HEAD].

#### r1, `.adb:65` (`Apply_Record_Failure`) — the arm is dead by a proved precondition

Current code [HEAD, `:51-72`]:
- `Apply_Record_Failure (Status, Text_Present, Exit_Code)`. The branch `if Has_Failure (Status)` (`:64`) and the `else` (`:66-68`) assign `Message_Recorded := Text_Present` on the first failure.
- Its only caller is `Record_Raised (Callback_Error)` (`:86-87`). `Record_Raised` has five callers, all passing `Outcome` = `Raised_Outcome` of the same status it gets as `Status`: `Report_Predicate` (`:265-270`, `Mw_Status_Of := Raised_Outcome (Run.Current.Status)`); `Report_Hooks` (`:293-295`, and `:334-336` behind `if Raised_Status_Of = Callback_Error`); and `Stage_Done` (`:480-483` and `:505-511`), where `Run.Current := Run.Raised_Snapshot` (`:482`, `:510`) runs before the call, so `Status_Of = Raised_Outcome (Run.Current.Status)` holds there too.
- `Raised_Outcome (S)` (`adb:18-19`) returns `Callback_Error` only when `not Has_Error (S)` and `S.Exit_Code = 0`. `Has_Error (S)` is `S.Phase = Phase_Error` (`.ads:108-109`); `Has_Failure (S)` is `S.Phase = Phase_Error or else S.Message_Recorded` (`.ads:111-112`).

Invariant that makes the arm dead:
- Pre of `Record_Raised` (new): `Outcome = Callback_Error => not Has_Error (Status) and then Status.Exit_Code = 0`. Proved at its callers, because `Raised_Outcome` is an expression function in the body and GNATprove sees its definition.
- Pre of `Apply_Record_Failure` (new): `not Has_Error (Status) and then Status.Exit_Code = 0`.
- Then in the branch `Has_Failure (Status)` with `not Has_Error (Status)`: `Has_Failure` reduces to `Status.Message_Recorded`. So `Status.Message_Recorded or else Text_Present` is always `True` in that branch, and the FALSE outcome of row 65 cannot occur.

Change: in the branch, `Status.Message_Recorded := True;`. **The `Text_Present` assignment stays in the `else` branch** (first failure: `Message_Recorded := Text_Present`, which may be `False`, as Terra r1 pointed out). `Apply_Set_Error` (`:37-38`) keeps its expression: it has no such Pre (Set_Error can arrive with `Has_Error` true) and its row is covered.

Proof: the two new Pre conjuncts are proved at the callers (SPARK On, expression functions visible). New VCs: the Pre checks at the two call sites. prove-diff risk: low; a VC that fails here means `Raised_Outcome` is not what the comment says, which is a finding, not a loss.

Tests: the TRUE branch is covered by `Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error` (inv); the FALSE row closes by construction. The first-failure assignment keeps `Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit` (inv).

#### r2, `.adb:232-233` (the `Stage_Pre_Hooks` arm of `Next`) — a state invariant, then a merged arm

What the arm is: the **invalid combination** `Run.Stage = Stage_Pre_Hooks` with `Run.Wait = Ready`, not an unreachable stage. `Next` reaches the arm only when the stage is `Stage_Pre_Hooks` and the wait is `Ready` (after the `Stopped` early return at `:211-214`). A Post on "the step that leaves" the stage does not exclude it: the step that **enters** `Stage_Pre_Hooks` (`:227-229`) also calls `Emit_Hooks`, which sets `Wait := Await_Hooks`, so the entry is consistent, but nothing forbids a later `Ready` in the same stage.

**State invariant (new, in the machine spec next to `Well_Formed`, `.ads:238-`):**

    Wait_Consistent (Run) :=
      Run.Stage = Stage_Pre_Hooks  ->  (Run.Wait = Await_Hooks or else Run.Wait = Stopped)

Every stage-setting and wait-setting site must establish it. Write sites [HEAD]:

| Site | Writes | Establishes the invariant because |
|---|---|---|
| `Start` (`adb:177-206`) | `Stage := Stage_Pre_Chain` | stage is not Pre_Hooks |
| `Setup_Chain` (`adb:125-149`) | `Stage := Stage` (Pre_Chain or Handler_Chain, `Pre` at `:128`); `Wait := Chain_Running` (`:148`) | stage is not Pre_Hooks (the Pre excludes it) |
| `Stop` (`adb:109-122`) | `Wait := Stopped` (`:120`), stage kept (Post `:115`) | Stopped is allowed |
| `Emit_Hooks` (`adb:152-165`) | `Wait := Await_Hooks` (`:158`) | allowed; Post to add: `Run.Wait = Await_Hooks` already holds (`.adb:155`) |
| `Next`, Predicates arm (`adb:221-230`) | `Stage := Stage_Pre_Hooks` (`:227`), then `Emit_Hooks` (`:229`) | stage and wait are set together: the state after `Emit_Hooks` is `Await_Hooks` |
| `Report_Predicate`, Predicate_Holds (`adb:255`) | `Wait := Ready` | runs under `Stage_Predicates` (Pre `.ads:326-327`) |
| `Report_Predicate`, Predicate_Raised (`adb:271-272`) | `Stage := Stage_Post_Hooks`, `Wait := Ready` | stage changes away |
| `Report_Hooks`, Continue (`adb:305-306`) | `Stage := Stage_Handler_Chain`, `Wait := Ready` | stage changes away |
| `Next`, chain end (`adb:495-498`, `513-514`) | `Stage := Stage_Predicates` / `Stage_Post_Hooks`, `Wait := Ready` | stage changes away |

Strengthening: `Next`'s Pre (`.ads:287`) gains `Wait_Consistent (Run)`; each site above gains it in its Post. Proof: GNATprove must discharge each Post (SPARK On); the invariant is inductive over these sites.

**Arm removal.** With the invariant and `Next`'s Pre (`Wait = Ready or Stopped`), the arm body `Emit_Hooks (Run, Point_Pre_Handler, Act)` is unreachable. But a `case` over `Stage_Kind` must still list the value, so the arm cannot simply be deleted, and a body that is not executed still counts as a violation. The row clears only when the arm's action is **merged into a covered arm**, without a new decision:

    when Stage_Pre_Hooks | Stage_Post_Hooks =>
       Emit_Hooks (Run, Hook_Point_Of (Run.Stage), Act);

where `Hook_Point_Of` is a constant array indexed by `Stage_Pre_Hooks .. Stage_Post_Hooks` (no decision). The Post_Hooks path (`:239-240`) is covered, so the merged statement is covered. Under `Wait_Consistent`, the Pre_Hooks element is never reached with `Ready`, so the merge changes no reachable behaviour.

Proof risk (prove-diff): about 10 new Post conjuncts and one Pre conjunct. Any Post GNATprove cannot discharge is a NEW unproved check: a human decision, not a silent edit. Run-time side: the Off callers (§B.3 caller map) call `Next` and `Report_*` with the `Machine` record, whose fields are visible (`.ads:196-233`). No Off caller writes the fields today [HEAD, grep]. So the new `Wait_Consistent` conjunct in `Next`'s Pre and in the `Report_*` Pres is **a run-time contract from the Off side** (checked under `-gnata`), and proof-backed only inside the unit. Making `Machine` a private type, or giving it a `Type_Invariant`, would enforce it at the Off boundary too: a follow-up decision (Q7 covers the release-build policy).

#### r3, `.ads:241, 243` (`Well_Formed`) — contract-only rows

`Well_Formed` is evaluated at run time by the Pre of `Chain_Next` (`.ads:360`, `:391`, `:409`) when contracts are on. The FALSE outcomes of `F < Entered ⇒ Consumed (F)` and `Raised ⇒ Raised_By in 1 .. Entered` cannot happen on a valid run, so no public-path test can make them FALSE: they are invariant predicates, not branches. **Open**: whether gnatcov drops a `Ghost` function used only in contracts from the `-gnata` coverage build. Spike in P7e-7. Q2.

#### Note on exec 404 (`.adb:404`, P7d-L1)

P7d-L1 left the `Chain_Next` MC/DC row (`Run.Chain_Handler and then Run.Entered = Run.Chain_Count`) without an LLR. It is not in the HEAD list (it is closed in the XML), so it stays out of the lot unless the spike shows otherwise.

### B.4 root_command, non-handler families (F5b-F5f; Off unit, run-time contracts only)

Every design-out here is a **run-time contract (checked under `-gnata`)** or a type-level change (not null, field type). No proof-backed claim is made for root_command.

| Family | Construct | Public-path test | Notes |
|---|---|---|---|
| F5b null root inside Run | Helpers read `Current_Root` only during `Run`. Pass the non-null root as a parameter from `Run_Core` and drop the `Current_Root = null` tests (1187, 1205, 1229, 2715, 2796, 2939, 4064, 4182). Pre `Root /= null` on the helpers is a run-time contract. | completion, help and dump invoked through `Run` (existing) | Off unit: no proof VC. |
| F5c provider null | `Current_Shortcut_Provider` is set once (`adb:10057` [inv]); make it `not null`, set by `Register_Builtin_Shortcut_Command`. Delete `No_Provider_Error` (2677) and the guards 2832-2834, 2891-2893. | shortcut add / remove / list through `Run` (existing, P7d-2c/2d) | type-level |
| F5d capacity | `Add_Argument` / `Add_Flag` / `Add_Option` (root and per-command) check `Root.Custom_Args.Count < Max_Custom_Args` and **silently drop** the registration when the cap is reached (`adb:1653-1683`, `:1843-1875`; `Max_Custom_Args = MAX_DECLARATIONS + BUILTIN_DECLARATIONS = 64 + 6 = 70`, `.ads:2227`, `:652`, `:2225`) [HEAD]. The FALSE arm is publicly reachable: user code can register more than 70. **Not** unreachable. Decision: Q1. | a 71st registration through the public API (to be written after Q1) | |
| F5e registry / ownership guards | Each row needs its own decision (invariant on the registry, type of the owner, or a reachable case). Listed in P7e-0. | per row | |
| F5f Example_At | `raise Program_Error` after the loop (`adb:2464` [HEAD]): a Pre `Position <= Example_Count` on `Example_At` makes the post-loop code dead; remove it. | the example listing through `Run` | Run-time contract. |
| F5g spellings | `Spellings_Conflict` (3546), `Build_Option_Definitions` (3645) re-check: conflict checked at Add; Pre on Build or a proved invariant. [SKETCH] | the conflict through the public Add_* API (existing) | |

### B.5 root_command `when others` handlers (8 sites [HEAD]) — Off-boundary work, block by block

Fact (A.5): root_command is outside SPARK, so **no handler guards SPARK On code**; the first decision of 2026-11-22 ("delete where SPARK On") has no case here. Under the second part of that decision, each handler that sits in Off code becomes one re-raise wrapper at a boundary plus an Xcov exemption. The human decides each block; this study lists the blocks and does not propose a choice between them.

**PROPOSAL — human decides, block by block:**

| Block (HEAD line) | Handler | Proposed action (for the human's block decision) |
|---|---|---|
| 3172 | `when others =>` | keep, re-raise wrapper + exemption, or delete: decide after P7e-0 classification |
| 4118 | `when others =>` | same |
| 5073 | `when others =>` | same |
| 6767 | `when others =>` (Write_Pending_Translator_Records path) | same |
| 8659 | `when others =>` (defect handler, inv 8685-8686) | same |
| 8813 | `when others =>` (defect handler, inv 8796-8820) | same |
| 8963 | `when others =>` (defect handler, inv 8964-8966) | same |
| 9037 | `when others =>` (defect handler, inv 9038-9040) | same |

The wrapper consolidation (one re-raise wrapper for all eight) is one option the human can choose; it is not decided here.

---

## C. Defects D-a … D-l

Each row: root cause (file:line; [HEAD] unless marked [inv]), fix, LLR, exact regression test (through the public path the LLR names), and API / .pot / golden impact.

| ID | Root cause | Fix | LLR(s) | Test | API / .pot / golden |
|---|---|---|---|---|---|
| D-a | Finalizer numbering exempts translator records only: `Translator_Records.Contains (Reported_Number)` (`root_command.adb:8581`) [HEAD], in the run loop `8576-8590`. A handler-chosen exit 4 is overwritten by a finalizer error → exit 2. | Keep the handler code; the finalizer error is numbered but does not change the code. | llr_1_cmd.22, llr_7_exit_codes.20 | `Test_Finalizer_Error_After_Handler_Exit_Keeps_Code_4` (through `Root.Run`) | none |
| D-b | `Post_Parse_Hook_Raised` arm (`adb:7970-7971` [HEAD]) calls only `Report_Raised_Hook`, dropping the recorded text. A hook rejection after a recorded failure emits only the rejection (pending path `adb:6911-6914`; `7964-7967` [HEAD]). `Run_Failure_Kind` at `adb:6777`. | Emit the recorded diagnostic first, then the raise or rejection text (`<recorded>; <rejection>`). | llr_7_exit_codes.19, llr_3_hooks.14 | `Test_Post_Parse_Raise_After_Recorded_Binding_Error_Writes_Recorded`; `Test_Post_Parse_Rejection_Joins_Recorded_Text` | msgid of the joined form: check (Q5) |
| D-c | Primary span by rule order, not command-line order (Constraint_Diagnostic region, [inv] 4531-4900). | Sort candidates by position; first in command line is primary. | llr_15_diagnostics.7 (AMEND: primary on the first in command-line order; others secondary) | `Test_Several_Forbidden_Primary_Is_First_In_Command_Line` (reverse rule order) | spans only |
| D-d | Value rule + `With_Message` + missing argument: value span primary, insertion secondary ([inv] ~4786-4806). | Insertion primary, value secondary. | llr_15_diagnostics.7 | `Test_Value_Rule_With_Message_Missing_Insertion_Is_Primary` | none |
| D-e | `root_command.adb:4737-4748` [HEAD]: a value-condition rule with no forbidden and no missing argument (`N_Conds >= 1 and then Has_Value_Role`) says `the combination of {0} is not allowed` (msgid at `:4742`) and then adds the note `condition of the rule: {0}` (`:4754-4764`). The bare presence `Fail` forms are not defects: two or more presence conditions give `options {0} cannot be used together` (`:4727-4736`, pinned by many tests and scenarios, §C.3, unchanged); one presence condition gives the validation result's own text (`:4749-4750`, unchanged). The `5051` of the P7d inventory is a stale pre-L2 line number; the live sites are 4727 and 4737. | In the value-condition branch: `Condition_Shown := True` and the message states the condition first, in the form of its siblings (`when '--age' < '18', '--nightclub' cannot be used`, `:4609-4660`): msgid `when {0}, the command line is not allowed`, `{0}` = `Rule_Text (Rule.Condition.all)`. The note at `:4754-4764` is then reachable by no path (it needs `Has_Value_Role and not Condition_Shown`, and `Has_Value_Role` implies the branch above): delete it and its msgid. | llr_9_val.17 (wording added), llr_15_diagnostics.7 bullet 3 (unchanged: it already says condition first) | `Test_Value_Condition_Without_Target_States_Condition_First` (value rule `--age < 18`, bare `Fail`, run `--age 5`): exact text in §C.3 | **.pot**: new msgid, two removed (§C.3) |
| D-f | Unknown-target error (msgid `"unknown command '{0}'"` at `adb:2757` [HEAD]; span `Help_Word_Loc`, body `adb:4180`) is written before an earlier hook warning; ordering site in `Handle_Help` [inv 2707-2740]. | Write the recorded items in recording order (warning first). | llr_7_exit_codes.19 | `Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order` | none |
| D-g | The deprecation loop (`root_command.adb:8157-8187` [HEAD]) runs over every `Root_Cmd.Custom_Args` entry, positionals included, and always uses msgid `option {0} is deprecated` (`:8171`) with `{0}` = `Typed_Name (Text, Reg_Arg)`. For a positional, `Run_Locations (J).First_Element` has no word token, so `Text` is the **value** typed (`:8164-8166`): today a deprecated positional `file` run as `app data.txt` says `option 'data.txt' is deprecated`. Wrong word and wrong name. The command text at `:8139` is another msgid. | Split by `Args.Is_Argument (Reg_Arg)`: a positional uses msgid `argument {0} is deprecated` (ctxt `warning`, code `deprecated-argument`) with `{0}` = `Quoted (Display_Name (Reg_Arg))`; the secondary span stays on the value token. Options and flags keep `option {0} is deprecated`. | llr_15_diagnostics.12 (extended to positionals: `argument '<name>' is deprecated`) | `Test_Deprecated_Positional_Warns_Argument` | **.pot**: one new msgid; the option msgid **stays** (§C.3) |
| D-h | `Should_Early_Exit` (`adb:1255-1287` [HEAD]) answers `--version` and `-V` at every level: the loop at `1279-1287` has no level check, and it is called at `adb:3926` for every command. The level-aware blanking at `adb:3886-3895` blanks the token **only when the built-in is shadowed**: a user declaration visible at that level, inheritance included, on a command below the root (`Builtin_Shadowed`, `adb:3834-3855`). | See the test plan and the fix below. | llr_1_cmd.58 (text aligned with the visible-declaration rule, `approved` → `implemented`, verification `review` → `test`); llr_8_parse.15 and llr_8_parse.41, whose texts today keep the built-in spelling recognized at a sub-command: amended, exact text in §C.1.1 | see below | none (behaviour); the diagnostic for a sub-command `--version` is the unknown-option text |
| D-i | `typed_constraints.adb:322` (range): `if Is_Present (Self.Option_Ref) then Cond_If.Add (...)`; the same guard at `:308` (comparison, Q6). An absent option is never added to the involvement list [HEAD]. | Add the option regardless of presence (no span: no token). | llr_9_val.4 (involvement); llr_15_diagnostics.7 unchanged (one span per involved argument **with a token**) | `Test_Range_Rule_Absent_Option_Is_Involved` (end-to-end, `Root.Run`) | msgid may change: Q5 |
| D-j | Root in `Mode_Topic`: branch `root_command.adb:7547-7548` (`when Cmd.Mode_Topic => Mode_Allows_Check := False`) and the topic checks at `7500`, `7535-7545` [HEAD]. `Set_Mode` (`.ads:204`, body `adb:1493-1498`) takes only the root command, so a root becomes topic only through it. | Run-time contract on `Set_Mode`: `Pre => Mode /= Mode_Topic`, unconditional (the procedure has no other target). The branch goes away. Q9 proposes, without reopening the decision, a different form; the Pre stands unless superseded. | none new (decided; the contract is stated in §D) | `Test_Root_Topic_Without_Handler_Is_Not_An_Error` (`aclida_run_core_tests.adb:410-430`, added in P7d-L2, `@covers llr_13_help_topics.9`; it runs a root set to `Mode_Topic` and asserts exit 0, empty stderr) is **rewritten**, not deleted: it asserts `Assertion_Error` from `Set_Mode (Root, Mode_Topic)` under `-gnata` (contract test kept, per Terra r1). Its `@covers llr_13_help_topics.9` becomes `--@covers none:` with the reason (a contract test of `Set_Mode`; no LLR states the contract, the decision does): llr_13_help_topics.9 keeps five tests on non-root topics (`aclida_run_core_tests.adb:390`, `aclida_help_topic_tests.adb:472, 514, 534, 556`), and its text (a topic with no handler is not an error) stays true. The header lists `aclida_run_core_tests.ads:17, 21` are updated | Public API: `Set_Mode` contract (§D) |
| D-k | `root_command.adb:7580` [HEAD] `if not Is_Empty (First_Arg) and then String_Types.Element (First_Arg, 1) /= '-'`: an empty word never reaches the unknown-command diagnostic (`:7581-7619`, msgid `unknown command '{0}'` at `:7589`). | The condition becomes `Is_Empty (First_Arg) or else Element (First_Arg, 1) /= '-'`; the empty word takes the existing path (`unknown command ''`, suggestions or hint, usage code). Dash-leading stays an option. cobra: `unknown command "x" for "root"` for any non-flag word (`existing/frameworks/cobra/args_test.go:395`); no clap or click test pins an empty word (grep finds none), so this is a decision by analogy, not by precedent. | new LLR (unknown command, empty word), meta.decision | `Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command` (`app ""`); the new decision's MC/DC needs three words: empty (new), plain and dash-leading (existing) | **.pot**: **no new msgid** (reuses `unknown command '{0}'`); only the `#:` references move (§C.3) |
| D-l | `Get_Engine` returns by value: `root_command.adb:1534-1537`, spec `.ads:294` [HEAD]. | Remove from the public API. | drop llr_1_cmd.61 (`llr_1_cmd.yaml:1286-1298`, `origin: synthesized`, no legacy lineage; the corpus has no retired status, so the item is deleted and `gmake validate-reqs` must accept the numbering gap, else the lot stops and asks) and its test | removes `Test_Get_Engine_Holds_Attached_Handler` (`aclida_root_command_branch_tests.adb:298-310`), the header references `aclida_root_command_branch_tests.ads:15, 24`, and the comment at `aclida_captured_run_tests.adb:4724` | Public API removal (§D). Callers: tests only [HEAD, ctx_search]. Docs: `docs/adr/0013-root-command-entry-point.md:151-157` (dated amendment), `docs/tech-specs/hook-points.md:38` (rewritten with §B.2.1) |

### C.1 D-h, fix and test plan (full)

**Current behaviour** [HEAD] (three sites answer or classify a version request):
- **Early exit.** `Should_Early_Exit` (`adb:1255-1308`) returns `Show_Version` for any exact `--version` or `-V` before `--` (loop `1279-1287`), at every command level; it is called at `adb:3926` on `Cmd_Args`, a copy of the lexed (bundle-expanded) `Argv` in which only a token that a visible user declaration shadows (the sub-command's own, or an inheritable one of an ancestor below the root) is blanked (`adb:3883-3899`, `Builtin_Shadowed`, `adb:3834-3855`). So a user `--version` visible at a sub-command (its own or an inherited one) works, and an undefined one still reaches `Should_Early_Exit` and prints the root version. That is D-h.
- **Parser classification.** For a flag token, `Is_Builtin` (`adb:4954-4967`) is true for `help` / `version` and the short spellings at any level, and `adb:5058-5062` makes the flag `BUILTIN_TARGET` unless a sub-command declares it at a visible level; `BUILTIN_TARGET` flags are only mirrored to the context (`adb:5536-5548`, "Step 7.5 reads them from the AST"). So a sub-command level `--version` is **not** an unknown option for the parser either.
- **In-run dispatch.** Step 7.5 (`adb:7862-7935`) answers the version only when `Version_Wanted and then Resolved_Cmd_Id = Root_Cmd.Root_Id` (`adb:7906`), already root-only. The comment at `adb:7863` ("Should_Early_Exit handles ... at the root level") describes the intent that the early exit does not meet.

**Consequence for the fix.** Masking the early-exit scan alone would not give llr_1_cmd.58: `sub --version` would pass the parser as a built-in, miss Step 7.5 (not the root) and run the sub-command's handler with the flag silently swallowed. Four coordinated changes are needed, in P7e-12 (the fourth found in round 5):
1. **Early-exit mask.** Pass `Should_Early_Exit` a copy that blanks **only the version tokens** at levels above 0 (`Levels (I) > 0`; `Levels` is 0-based, root = 0): `Early_Args (I) := (if Levels (I) > 0 and then (Arg = "--version" or else (Version_Short /= NUL and then Arg = "-" & Version_Short)) then Empty_String else Cmd_Args (I))`. The mask does not touch `--help` / `-h` (their early exit and sub-command help stay) nor `__complete` / `__dump-registry` (the bypass at `:1268-1275`). Do not blank the token in the parser's input.
2. **Parser classification.** The version spellings are built-in only at the root level: in the flag arm of the classifier (`adb:5058-5062`) the condition `Is_Builtin (...)` is refined to exclude the version spellings when `Level > 1` (`Level` of the classifier is 1-based, root = 1: `adb:5021`). An undefined `--version` / `-V` at a sub-command then takes the existing `OUT_OF_SCOPE_TARGET` path (`adb:5064-5069`) and ends in the unknown-option diagnostic with the unchanged msgid `unknown option '{0}'`. A user declaration visible at that level, inheritance included (llr_8_parse.39, nearest visible declaration), still wins (`Bind_Target`), so `Test_Sub_Command_Version_Option` is unchanged.
3. **Step 7.5.** The clause `Resolved_Cmd_Id = Root_Cmd.Root_Id` (`adb:7906`) stays only if it can still be false when `Version_Wanted` is true: a **user-defined flag** named `version` at a sub-command makes `AST.Has_Flag (Tree, "version")` true there. That case needs a test (user flag `--version` at a sub-command: no version output, the flag binds) or the clause is dead and goes (P7e-12 decides on the coverage row, no Xcov).
4. **Did-you-mean candidates.** `Visible_Option_Names` (`adb:908-944`), the candidate list of an unknown long option (`adb:7101-7106`), adds the built-in `--version` at every level (`:942`, unconditional). Once a sub-command `--version` is an unknown option, its own diagnostic would then say `help: a similar option exists: '--version'` (distance 0), and a typo `sub --verison` would suggest a spelling that is unknown at that level. llr_15_diagnostics.8 (`llr_15_diagnostics.yaml:215-241`) already requires the candidates to be "the options visible at that level", so its text stays and the code follows it: add `--version` only when `Level = 0` (the `Level` it receives is the lexer level of the token, `Level_Of` at `adb:7274-7275`, from the two callers `:7379-7384` and `:7488-7493`: 0 at the root); `--help` stays at every level. A user `--version` visible at the level is already added by the loop (`:926-940`). Tests (`@covers llr_15_diagnostics.8 llr_1_cmd.58`): `sub --version` gives the unknown-option error with no `similar option` line naming `--version`; `sub --verison` does not suggest `--version`; root `app --verison` still suggests `--version` (no existing test pins a `--version` suggestion: `grep -rn "mean '--version'\|similar option.*--version"` over `libs/` finds none).

**Test plan, preserving the user-defined behaviour** (`aclida_level_classification_tests.adb`):
- Keep unchanged: `Test_Sub_Command_Version_Option` (`:98-133`): the attached form `install --version=2.0` and the separate form `install --version 2.0` bind the user option, and `--version` at the root prints the built-in (`:128-131`).
- **Change (three tests pin the old behaviour)**: (1) `Test_Builtin_Version_At_Sub_Level` (`aclida_level_classification_tests.adb:136-146`, `@covers llr_8_parse.41`, comment "AC14 (unchanged)") asserts that `sub --version` prints `app 1.0`; (2) `Test_AC14_Builtins_In_Scope_Everywhere` (`aclida_option_level_binding_tests.adb:423-445`, `@covers llr_8_parse.41`) runs `Check ("sub --version")` at `:444`, which asserts exit success, no unknown-option call and no handler. (3) `Test_Global_Flags_Around_Nested_Sub_Commands` (`aclida_level_classification_tests.adb:387-470`, `@covers llr_8_parse.15`) runs `grp leaf --version` at `:447-453` and asserts exit success, no handler and stdout `app 1.0` ("the root built-in"). All three are the behaviour D-h reverses, and two LLRs state that behaviour today: llr_8_parse.15 calls the built-in `--version` ROOT-ONLY (`llr_8_parse.yaml:302-305`) but its next clause (`:305-307`) says that where a sub-command does not declare its own `--version` "the built-in spelling stays recognized at its level (llr_8_parse.41)", which is what (3) pins (it `@covers llr_8_parse.15`); llr_8_parse.41 (`:817-826`) keeps `--version`/`-V` "in scope at every level", which (1) and (2) pin. Both texts are amended in the same lot (§C.1.1). Flip (1): `sub --version` on a sub-command where no user `--version` is visible (neither its own nor an inherited one) exits with the usage code and prints the unknown-option text; same for `sub -V`. In (2) remove `Check ("sub --version")` (`sub -h` and `sub sub2 --help` stay: help is unchanged), retitle the test (`:491-492`, "built-in -h/--help in scope at every level") and assert the unknown-option outcome in (1). In (3) replace the `grp leaf --version` block (`:445-453`) by the unknown-option usage error (exit usage code, `unknown option '--version'`, no handler, empty stdout); the root `--version` block (`:435-441`) and the `grp leaf --help` / root `--help` blocks (`:455-470`: the leaf help does not list `--version`) stay. Tags after the flip: (1) `@covers llr_8_parse.41 llr_1_cmd.58`; (2) keeps `@covers llr_8_parse.41` (help half); (3) `@covers llr_8_parse.15 llr_1_cmd.58`. Comments and titles to rewrite with them: `aclida_level_classification_tests.adb:135` ("AC14 (unchanged)"), `:443` ("the spelling reaches the root built-in"), `:478` (registration title "Built-in --version at a sub level (027 AC14)"); `aclida_option_level_binding_tests.adb:492`. **LLR**: §C.1.1.
- **The documentation already agrees with the fix** [HEAD]: the help builder lists `--version` only for the root (`aclida-cli-help-builder.adb:774`, `Is_Root_C`) and shell completion offers it only when the target has no parent (`aclida-cli-completion-engine.adb:404-408`); `aclida_help_layout_tests.adb:770-794` pins the root rows. D-h aligns the parser with them. The docgen goldens show the built-in `--version` on root pages only (`libs/docgen/test-data/goldens/*/showcase_app.{1,md}`; the `*-version.1` pages are a user command named `version`), so no golden changes (§C.3).
- Add (P7e-12 test plan, each through `Root.Run`, `@covers llr_1_cmd.58` unless stated): `sub -V` (undefined) → unknown option; **nested** `grp leaf -V` and `sub sub2 --version` → unknown option (levels 2 and 3 of the `Levels` array and of the classifier); a root user flag that takes `-V` (the built-in is then long-only, llr_1_cmd.15): inheritable (the default), `sub -V` binds the root user flag (llr_8_parse.39; expected to be today's behaviour, pinned because the classifier condition changes), and `sub --version` is an unknown option; declared not inheritable, `sub -V` is an unknown option; user **flag** `--version` at a sub-command → binds, no version output (the Step 7.5 clause of §C.1 item 3; `@covers llr_8_parse.39`); **bundled** `sub -qV` with an inheritable root flag `-q` → `-V` is an unknown option of `sub` (the root bundle `-qV` of llr_1_cmd.59 stays answered: `aclida_root_command_branch_tests.adb:231-261`); **root-level token before the sub-command word** `app --version sub` → prints the version, exit 0, no handler (the mask and the classifier work by token level, not by resolved command; `@covers llr_8_parse.15` as amended); **Permissive mode** `sub --version` → the unknown option is ignored and the sub-command's handler runs, no version output (llr_8_parse.40; `@covers llr_8_parse.40 llr_1_cmd.58`). Collector mode follows the same llr_8_parse.40 path and needs no separate test.
- The complete inventory of every version expectation in the repository is §C.1.2.

#### C.1.1 D-h, requirement amendments (exact proposed text)

Decision traced: version requests are root-only; on a sub-command the `--version` / `-V` spellings bind to a user declaration visible at that level, inheritance included, and are unknown options otherwise (human decision 2026-11-22, recorded in `llr_1_cmd.58` `meta.decision`; restated 2026-11-23 in the P7d-2k notes, §0.1). Three items change, in P7e-12 (the rule is the same in all three and everywhere else in this study: at a sub-command level, a user declaration visible at that level, inheritance included; otherwise an unknown option), in the same commit as the code; every other requirement that mentions the version flag is listed after them with the reason it stays.

**llr_8_parse.15** (`requirements/llr/llr_8_parse.yaml:289-319`). Only the last bullet changes; `status` stays `implemented` (the code meets the new text in the same commit).

Today (`:302-307`):

      * The built-in ``--version`` flag is ROOT-ONLY: it is declared on the
        root command alone, is not inheritable (it is not listed in a
        sub-command's help, llr_21_command_ir_json_dump.18 and .20) and always
        reports the root application's version; a sub-command may declare its
        own ``--version`` (llr_8_parse.39), and where it does not, the built-in
        spelling stays recognized at its level (llr_8_parse.41).

Proposed:

      * The built-in ``--version`` flag is ROOT-ONLY: it is declared on the
        root command alone, is not inheritable (it is not listed in a
        sub-command's help, llr_21_command_ir_json_dump.18 and .20), always
        reports the root application's version and is recognized only at the
        root level, before the first sub-command word; at a sub-command level
        its ``--version`` and ``-V`` spellings bind to a user declaration
        visible at that level, inheritance included (llr_8_parse.39), and are
        an unknown option otherwise (llr_8_parse.40, llr_1_cmd.58).

`meta.decision`: keep the A38 / W5-Q1 text and append `; KI-048 P7e D-h (human decision 2026-11-22, llr_1_cmd.58; restated 2026-11-23): the built-in version spelling is no longer recognized at a sub-command level; there it binds to a user declaration visible at that level, inheritance included, and is an unknown option otherwise.`

**llr_8_parse.41** (`:817-837`). `status` stays `implemented`.

Today (`:819-826`):

      The framework shall report an out-of-scope occurrence with the precedence
      of a genuinely unknown option (after command resolution and before the
      in-run help and version dispatch, topic dispatch, unknown-command
      detection, the surplus-positional check and the repeated-occurrence
      check), keep the built-in ``--help``/``-h`` and ``--version``/``-V``
      flags in scope at every level, and classify each command-line element
      with the declarations visible at its level so that the nearest visible
      declaration decides the token shape.

Proposed:

      The framework shall report an out-of-scope occurrence with the precedence
      of a genuinely unknown option (after command resolution and before the
      in-run help and version dispatch, topic dispatch, unknown-command
      detection, the surplus-positional check and the repeated-occurrence
      check), keep the built-in ``--help``/``-h`` flags in scope at every
      level and the built-in ``--version``/``-V`` flags in scope at the root
      level only, so that at a sub-command level these spellings bind to a
      user declaration visible at that level, inheritance included, and are
      unknown options otherwise (llr_8_parse.15, llr_1_cmd.58), and classify
      each command-line element with the declarations visible at its level so
      that the nearest visible declaration decides the token shape.

`meta.decision`: keep the split text and append `; amended KI-048 P7e D-h (human decision 2026-11-22, llr_1_cmd.58; restated 2026-11-23): the built-in version flags are in scope at the root level only.`

**llr_1_cmd.58** (`requirements/llr/llr_1_cmd.yaml:1245-1259`). Its text (`:1247`) names no exception for a user declaration, so a reader could take it to forbid the inherited root user `-V` of §C.1 (that flag binds at the sub-command). Aligned to the same rule.

Today (`:1247`):

      When a version request appears on a sub-command, the framework shall treat the built-in version flag and its ``-V`` short spelling as unknown options of the resolved sub-command, so that the version is not written.

Proposed:

      When a version request appears on a sub-command and no user declaration of its spelling is visible at that level, inheritance included (llr_8_parse.39), the framework shall treat the built-in version flag and its ``-V`` short spelling as unknown options of the resolved sub-command (llr_8_parse.40), so that the version is not written.

Then: `verification`: the `review` entry with the "KI-048 D-h ... not met by the code yet" justification becomes `test`. `status`: `approved` → `implemented`. `meta.decision`: replace the sentence "The code does not do this yet (defect D-h); the statement is written as decided, no test pins the current behaviour." by "Implemented in KI-048 P7e-12 (early-exit mask, parser classification, Step 7.5 clause, did-you-mean candidates; study §C.1)."

**Requirements that mention the version flag and stay unchanged** (none of them states a sub-command rule) [HEAD, `grep -rn` of `--version`, `-V`, `Version_Wanted`, `Should_Early_Exit` over `requirements/`]:

| Item | Statement | Why it stays |
|---|---|---|
| `conops.md:26, 85` | every program answers `--version` | program level (root) |
| `hlr_1_cli_commands.2` (`hlr_1_cli_commands.yaml:28`) | the root carries the built-in `--version`/`-V` | root |
| `llr_1_cmd.6` (`llr_1_cmd.yaml:125`), `llr_12_help.30` (`llr_12_help.yaml:898`) | "`--help`/`-h` and `--version`/`-V` are unchanged everywhere" | the bullet scopes the leafless-root **word** rule (`help` / `version` as words); it says that rule does not touch the flags, not at which level a flag is valid, which llr_8_parse.15 / .41 and llr_1_cmd.58 state |
| `llr_1_cmd.10`, `.11`, `.12` (`:203`, `:221`, `:237`) | built-in `--version`/`-V` on the root command | root |
| `llr_1_cmd.14` (`:277`) | the `version` sub-command | a command word, not the flag |
| `llr_1_cmd.15` (`:297`, `:306`) | user `-V` leaves the built-in long-only; "the root-only `-V` follows the root's own visible declarations (llr_8_parse.39, llr_8_parse.41)" | already root-only; its reference to .41 stays valid after the amendment |
| `llr_1_cmd.56`, `.57`, `.59` (`:1221`, `:1234`, `:1262`) | the version output of a **root** command line, bundled root `-V` | root |
| `llr_7_exit_codes.19` (`llr_7_exit_codes.yaml:496`) | "A root `--help` or `--version` is answered before any binding" | root |
| `llr_21_command_ir_json_dump.18`, `.20` (`:735`, `:803`), `.8`, `.11` and `.23` (`:323`, `:433`, `:1023`) | the dump emits `--version` on the root only; `Should_Early_Exit`-style dispatch of `__dump-registry` | root / dump; the function is not edited |
| `llr_39_nfr.7` (`llr_39_nfr.yaml:151`) | the client check runs `client --version` | root |

Legacy lineage: `docs/requirements/02-functional/cli/parse.sdoc:187` ("global by default"), `:1385`, `:1447-1448` (AC14: `app sub --version` "behave as today at every level") state the superseded behaviour. They are lineage only (`docs/requirements-migration-map.md`), not maintained, and are not edited; the map rows that P7e-12 changes (`:351` llr_8_parse.15, `:369` .41, `:931` llr_1_cmd.58) are re-rendered by `gmake validate-reqs` (§E gate 5).

#### C.1.2 D-h, every version expectation in the repository

**How the inventory was built (round 5; the commands are given so the claim can be re-checked).** Round 4 piped its grep through `grep -v '/bin/'` to drop build outputs, which also dropped every BBT line (`When I run ./bin/<app> --version`); round 5 re-runs everything over `git ls-files` (tracked files only, so no build output and no `engine/report/.venv`) with no path filter. Run from the repository root at HEAD:

    # 1. BBT scenarios (38 files: libs/*/examples/*/tests/*.md, libs/docgen/tests/e2e/aclida_doc.md)
    git ls-files -- '*.md' | grep -E '/tests/(e2e/)?[^/]+\.md$' > /tmp/bbt.txt
    xargs grep -niE -e '--version' < /tmp/bbt.txt                         # long spelling, any case
    xargs grep -nE '(^|[^A-Za-z0-9_-])-[A-Za-z]*V\b' < /tmp/bbt.txt        # -V alone or in a bundle (case-sensitive: -v is --verbose)
    xargs grep -niE '\bversion' < /tmp/bbt.txt | grep -v -- '--version'   # the word: scenario titles, the version command, data
    # 2. alire.toml (every crate, example and test manifest)
    git ls-files -- '*alire.toml' | xargs grep -nE -e '--version' -e '(^|[^A-Za-z0-9_-])-[A-Za-z]*V\b'
    git ls-files -- '*alire.toml' | xargs grep -niE '\bversion\b' | grep -vE '^[^:]+:[0-9]+:\s*version\s*=|_version|"[~^<>=]'
    # 3. CHANGELOG
    grep -nE -e '--version' -e '(^|[^A-Za-z0-9_-])-[A-Za-z]*V\b' CHANGELOG.md
    grep -niE '\bversion' CHANGELOG.md | grep -v -- '--version'
    # 4. Everything else tracked (sources, tests, goldens, fixtures, tools, docs, requirements)
    git ls-files -- libs tools engine .github Makefile docs requirements README.md STATUS.md \
      | xargs grep -nIE -e '--version' -e '(^|[^A-Za-z0-9_-])-[A-Za-z]*V\b' \
                        -e 'Version_Wanted|Should_Early_Exit|Show_Version'      # 121 files
    git ls-files -- 'libs/*/tests/src/*' | xargs grep -nE "'V'|\"V\"|\"version\""  # short names and flag-name lookups in AUnit

Every hit is in a row below. Hits that are not this framework's flag are grouped at the end of the table (another tool's `--version`, zsh's own `-V`, `-v` / `--verbose`, package or document version data). Classes: **flips** (an assertion changes), **text** (a comment, title or document sentence to amend), **new** (an entry the plan adds), **unchanged**.

| Location [HEAD] | What it pins | Class |
|---|---|---|
| `aclida_level_classification_tests.adb:136-146` `Test_Builtin_Version_At_Sub_Level` | `sub --version` prints `app 1.0` | **flips** (1) |
| `aclida_option_level_binding_tests.adb:444` in `Test_AC14_Builtins_In_Scope_Everywhere` | `Check ("sub --version")`: success, no unknown option | **flips** (2) (call removed; the unknown-option outcome is asserted by (1)) |
| `aclida_level_classification_tests.adb:445-453` in `Test_Global_Flags_Around_Nested_Sub_Commands` | `grp leaf --version` prints the root version | **flips** (3) |
| `aclida_level_classification_tests.adb:135, 443, 478`; `aclida_option_level_binding_tests.adb:492` | comments and registration titles of (1)-(3) ("AC14 (unchanged)", "reaches the root built-in", "Built-in --version at a sub level", "-h/--help/--version in scope at every level") | **text** |
| `aclida_command_options_tests.adb:119-122` | comment: "the framework's global-by-default built-in of llr_8_parse.15"; the assertion `Opt.Is_Global (Flag)` (`:129`) pins the `Make_Version_Flag` factory, which `Root_Command` does not use (the comment says so) | **text** (the comment already contradicts llr_8_parse.15 at HEAD; reword to "root-only"); assertion **unchanged** |
| `aclida_level_classification_tests.adb:98-133` `Test_Sub_Command_Version_Option` | user option `install --version=2.0` / `--version 2.0` binds at the sub-command; root `--version` prints | unchanged |
| `aclida_level_classification_tests.adb:229-234, 303-308, 384-386, 435-441, 455-470` | root `--version`; header comment (root-only, reports the root version); leaf help does not list `--version`, root help does | unchanged |
| `aclida_level_classification_tests.adb:212, 265-299`; `aclida_run_reset_tests.adb:269-321`; `aclida_help_encoding_tests.adb:97` | the word / command `version` (llr_1_cmd.14), not the flag | unchanged |
| `aclida_root_command_branch_tests.adb:185-229` (`--version`, `-V`), `:231-261` (`-qV`) | root version output, llr_1_cmd.56 / .57 / .59 | unchanged |
| `aclida_captured_run_tests.adb:1783-1784` (`-aV`), `:1829` (comment), `:2979-2992`, `:5311` | root bundle and root `--version` with a raising finalizer | unchanged |
| `aclida_lost_reader_tests.adb:120-156, 511, 750, 786` | root `--version` with a lost stdout | unchanged |
| `aclida_run_reset_tests.adb:514-552, 571-572, 587-620, 633, 851` | root `-V` / `--version` across runs, user `-V` at the root | unchanged |
| `aclida_run_core_tests.adb:109, 433-451, 470` | user `-V` at the root binds the user flag | unchanged |
| `aclida_delimiter_dispatch_tests.adb:483-517, 1228-1240` | unit tests of `Should_Early_Exit` (`--` delimiter) | unchanged (the function is not edited; the mask is in its caller) |
| `aclida_delimiter_dispatch_tests.adb:658-673, 1268` | `app -- -V` binds `-V` as an operand | unchanged |
| `aclida_completion_tests.adb:1040-1043, 1081, 1102` | completion offers `--version` at the root only | unchanged |
| `aclida_completion_tests.adb:1135-1177` | unit tests of `Should_Early_Exit` with `__complete` | unchanged |
| `aclida_cli_parsing_parser_tests.adb:243-256` (spec comment `.ads:63-64`) | the parser surfaces `h` and `V` of `-hV` / `-Vh` as flag nodes (no level, no `Root_Command`) | unchanged |
| `aclida_command_serialization_tests.adb:12, 2344, 2439-2475` `Test_Builtin_Version_Flag` | the dump carries `--version` with `-V`, no `recursive`, built-in, no default, no env name, and exactly once (`:2475`, "on the root only") | unchanged (the dump is already root-only; P2 of Terra r4) |
| `aclida_command_serialization_aclida2_tests.adb:365, 381-382` | built-in names; `--version` is `x-aclida-builtin` | unchanged |
| `aclida_doc_facts_tests.adb:217, 237-252` | dump role `version`; the root built-in is long-only under a user `-V` | unchanged |
| `aclida_inherited_help_tests.adb:135, 189-219` | sub-command help does not list `--version`; its dump object has no `recursive` | unchanged |
| `aclida_root_command_tests.adb:130-131, 524, 607-608, 995, 1385` | root help lists `--version`, sub-command help does not | unchanged |
| `aclida_help_layout_tests.adb:448, 480, 545, 786` | root help rows | unchanged |
| `aclida_error_tests.adb:183`, `aclida_suggestions_tests.adb:381, 404` | `--version` as a string in a suggestion candidate list | unchanged |
| `libs/cli/examples/package_manager_app/tests/package_manager_app.md:7, 80-102` (source `package_manager_app.adb:32, 122, 150`) | user option `install --version`: `=2.0` and separate value bind; a missing value is `option '--version' requires a value` | unchanged (a user declaration visible at that level) |
| BBT "the version flag prints the application version", root `./bin/<app> --version`: `advanced_parsing.md:151-153`, `command_shortcuts.md:89-91`, `completion_demo.md:306-308`, `constrained_strings_demo.md:150-152`, `doc_producer_demo.md:228-230`, `env_mapping.md:135-137`, `env_vars.md:140-142`, `flags_demo.md:138-140`, `git_like_app.md:284-286`, `hello_world.md:33-35`, `hook_points.md:167-169`, `ls_like.md:236-238`, `options_demo.md:238-240`, `package_manager_app.md:259-261`, `positional_args_demo.md:152-154`, `prerequisites.md:63-65`, `subcommands_app.md:96-98`, `telemetry_hook.md:62-64`, `validation_app.md:141-143`, `value_provider_dotenv.md:49-51` (all under `libs/cli/examples/<app>/tests/`) | the root `--version` prints the application name and version, exit 0 | unchanged (root level, llr_1_cmd.56) |
| BBT `libs/cli/examples/showcase_app/tests/showcase_app.md:21, 26` | root `--version`: nothing on stderr, the version on stdout | unchanged (root) |
| BBT `hello_world.md:62-73`, `ls_like.md:7, 21-28` (`libs/cli/examples/<app>/tests/`) | on a leafless root `version` is an ordinary word (llr_1_cmd.6) | unchanged (the word, not the flag) |
| BBT `doc_producer_demo.md:21, 83, 92, 209`, `help_demo.md:33`, `package_manager_app.md:83` (prose of the user-option scenario), `149-219` (package data), `libs/docgen/tests/e2e/aclida_doc.md:48, 254` | `info.version` of the dump, a `<version>` default hint, package versions, prose | unchanged (not the flag) |
| BBT `-v` hits of the case-insensitive grep (`advanced_parsing.md`, `defaults_demo.md`, `flags_demo.md`, `git_like_app.md`, `help_demo.md`, `help_styles_demo.md`, `hook_points.md`, `package_manager_app.md:34, 271`, `relationships_demo.md`, `telemetry_hook.md`, the `cat -v` pipes of `hello_world.md`, `ls_like.md`, `libs/{reflow,style}/examples/*/tests/*.md`) | `-v` / `--[no-]verbose`, `cat -v` | unchanged (not the flag; the case-sensitive `-V` grep finds only `validation_app.md:160`) |
| alire.toml comments: `libs/cli/examples/hello_world/alire.toml:20`, `libs/cli/examples/translator_failure/alire.toml:20` (`./bin/<app> --version # prints version`), `libs/cli/examples/subcommands_app/alire.toml:4` ("automatic --help/-h and --version/-V") | usage notes of the root built-in | unchanged (root) |
| alire.toml other `version` hits: `libs/cli/examples/doc_producer_demo/alire.toml:10` (`info.version - Set_Version`), `engine/ada_tracer/alire.toml:39` (system crate versions); every `version = "..."` manifest field and dependency constraint (filtered out by command 2) | crate metadata | unchanged (not the flag) |
| `CHANGELOG.md:19` (`### Added`: "auto-generated `--help` and `--version`"), `:21-24` (built-in `help` / `version` sub-commands on a root with sub-commands; "stable help and version flag handles and a per-level resolved spelling", the per-level `-h` / `-?` help spelling), `:268` (help and version output order), `:291` (`### Removed`: no `help` / `version` sub-commands on a leafless root), `:359` (`### Fixed`: a callback error before a help or version request exits 3) | released-history entries under `[Unreleased]`, none of which states a sub-command version rule | unchanged |
| `CHANGELOG.md` `## [Unreleased]` → `### Changed`, P7e-12 | "A sub-command no longer answers `--version` / `-V` with the application version: there the spellings bind to a user declaration visible at that level, inheritance included, and are unknown options otherwise (KI-048 D-h)." | **new** (§E gate 8; no `!` / `BREAKING CHANGE`) |
| `libs/cli/examples/validation_app/tests/validation_app.md:159-160` | root help: `--version` long-only under a user `-V` | unchanged |
| `libs/cli/examples/doc_producer_demo/tests/doc_producer_demo.md:219` (README `:63`) | `config get --help` does not list `--version` | unchanged |
| `libs/cli/examples/{flags_demo,hello_world,subcommands_app}` sources and `subcommands_app/alire.toml:4` | comments on the root built-ins | unchanged |
| `libs/docgen/tests/src/aclida_docgen_options_tests.adb:205, 306-311`; BBT `libs/docgen/tests/e2e/aclida_doc.md:57-59` ("the version flag prints the tool version") | `aclida-doc --version` (root) is a framework early exit and prints the version | unchanged |
| `libs/docgen/tests/src/aclida_docgen_json_reader_tests.adb:895`; `libs/docgen/test-data/dumps/{showcase_app,doc_producer_demo,hello_world}.json`; `goldens/{man,markdown}/{showcase_app,doc_producer_demo,hello_world}/*` | the root `--version` object and the root page rows | unchanged |
| `libs/docgen/src/aclida_docgen-{options.adb:476, options.ads:282, 321, command.ads:16, command_handlers.ads:17, model.ads:169}`, `aclida_docgen_main.adb:85` | comments on the root early exit | unchanged |
| `tools/check_client_no_ada2022.sh:182-188` (llr_39_nfr.7) | `client --version` (root) | unchanged |
| `docs/adr/0030-diagnostic-value-and-rendering.md:231` | "The early `--help` / `--version` exit reads only the root-level elements." | unchanged; for `--version` the fix makes the code match it (today the early exit scans every level, §C.1); its `--help` half is outside P7e |
| `docs/adr/0013-root-command-entry-point.md:16, 35, 53, 83, 106`; `0028:80, 109`; `0033:129`; `0042:725` | root built-ins, docgen early exit, dump role, run of an in-run version request | unchanged |
| `docs/guide/reference/api-command.md:37`, `api-exit-codes.md:81`; `docs/guide/tutorials/01-getting-started.md:5, 227, 271, 297, 306`; `docs/guide/how-to/customize-help.md:139` | root built-ins, root help rows | unchanged; the CHANGELOG entry of P7e-12 (§E gate 8) states the sub-command behaviour |
| `docs/architecture/03-building-blocks.md:96`, `04-runtime-view.md:12, 21`; `docs/features.md:29-30, 298` | root built-ins, early exit | unchanged |
| `docs/tech-specs/{command-ir-json-dump.md:162, 260, 358-359, delimiter-operand-dispatch.md:22-23, 42, 135-136, 345-346, option-occurrence-policy.md:310-312, 401, help-pipeline-redesign.md:948, shell-completion-polish.md:225}` | feature specs of earlier lots (root early exit, delimiter, dump) | unchanged (historical design records) |
| `docs/tech-specs/ki-024-duplicate-positionals.md:10-11`; `docs/improvement-backlog.md:84, 804-806, 908, 934, 1041-1079, 1095, 1150` | historical notes (KI-024 deferral, examples audit) | unchanged (history) |
| `docs/requirements/02-functional/cli/{parse,cmd,help,config,command-ir-json-dump,markdown-docs}.sdoc` | legacy StrictDoc lineage (`parse.sdoc:1447-1448` is the superseded AC14) | unchanged (lineage only, §C.1.1) |
| `libs/cli/src/aclida-cli-commands-root_command.adb:7318-7320` (comment "Step 1-2: --version and --help early exit. A sub-command declaration of the same spelling shadows the built-in at its level"), `:1277` (comment of the `--version` loop), `:908-911` (comment of `Visible_Option_Names`: "plus the built-in --help and --version") | source comments that describe the old rule | **text** (P7e-12, with changes 1 and 4 of §C.1) |
| `libs/cli/src/aclida-cli-commands-root_command.adb:7863-7865` ("Should_Early_Exit handles ... at the root level"); `root_command.ads:16, 28, 162, 1806, 2128-2146` (root built-ins, `Should_Early_Exit` spec) | comments and the spec of the unchanged function | unchanged (the first becomes true with change 1) |
| `libs/cli/src/aclida-cli-command-options.ads:23, 105` | the `Make_Version_Flag` factory's kind (`--version, -V`), not used by `Root_Command` | unchanged |
| `libs/cli/src/aclida-cli-completion-shells-zsh_backend.adb:101` (`flags+=(-V unsorted)`) | zsh's own `compadd -V` option in the generated script | unchanged (not the flag) |
| AUnit `"version"` data hits: `aclida_command_serialization_authors_tests.adb:190`, `aclida_command_serialization_tests.adb:337, 493, 500, 1797`, `aclida_command_serialization_aclida2_tests.adb:241`, `aclida_doc_facts_tests.adb:117`, `aclida_execution_tests.adb:603-608`, `aclida_shell_backend_tests.adb:713`, `aclida_completion_tests.adb:3056`, `libs/docgen/tests/src/aclida_docgen_dump_fidelity_tests.adb:54, 175, 207, 224`; `aclida_integration_tests.adb:252` (a parser-unit option `-V` of a config set) | `info.version` of the dump, metadata, environment names, a parser fixture | unchanged (not the flag) |
| Another tool's `--version`: `Makefile:130-152, 440, 523`; `tools/{check_toolchain.sh:26, prove_lib.sh:54, loc_report.ts:124, ci/ci_tools.sh:79, ci/self-hosted/Dockerfile:61}`; `engine/report/src/vreport/emit.py:157`; `docs/plans/studies/{s1-middleware-next,world-prototype}-2026-11.md` (`gnat --version`) | `gnatprove`, `gnatcov`, `gnat`, `deno`, `scc`, `uv`, CI tools | unchanged (not the flag) |
| `docs/tech-specs/config-v2.md:175` | a config-v2 test plan row: the rendered `--help` / `--version` equal the flag objects' long names | unchanged (spelling, not level) |
| `docs/requirements-migration-map.md:351, 369, 931` | rendered status / decision of llr_8_parse.15, .39-.41, llr_1_cmd.58 | regenerated by `gmake validate-reqs` (not hand-edited) |
| `requirements/` | §C.1.1 | **text**: llr_8_parse.15, .41, llr_1_cmd.58 amended; the rest unchanged (llr_15_diagnostics.8 included: change 4 brings the code to its text) |

### C.2 D-i and comparison guard

Q6 asks whether the comparison condition at `typed_constraints.adb:308` gets the same change. Until decided, D-i changes only line 322.

### C.3 Golden inventory (resolved at HEAD; replaces the deferral to P7e-0)

**What was searched.** The exact msgids and rendered texts, by `grep -rn`, over: the AUnit expectations (`libs/cli/tests/src/*.adb`), the three golden files `libs/cli/tests/golden/{diagnostics,root_run,split_parse}.golden`, the bbt scenarios that `tools/run_e2e.sh` runs (`libs/cli/examples/*/tests/*.md`, 26 files, and `libs/docgen/tests/e2e/aclida_doc.md`), the docgen fixtures (`libs/docgen/test-data/{goldens,dumps}`, `libs/docgen/tests/src`), `docs/guide`, `docs/contributing`, and the catalogue `libs/cli/po/aclida_cli.pot`. `existing/spec-cli` is not in this repository and is out of scope.

**Catalogue mechanics.** There is no `gmake` target for the catalogue. It is regenerated by `tools/i18n_extract/scripts/regen_pot.sh` and CI runs `tools/i18n_extract/scripts/regen_pot.sh --check` (`.github/workflows/ci.yml:1277`): a byte comparison, so **every sub-lot that moves a line of `aclida-cli-commands-root_command.adb` regenerates the `#:` references** (the catalogue carries them, e.g. `#: src/aclida-cli-commands-root_command.adb:4741`). That is a gate of every root_command lot, not only of the three below.

| Defect | Files that pin the text today | Before → after | Catalogue (`libs/cli/po/aclida_cli.pot`) |
|---|---|---|---|
| D-e | **None.** `the combination of` occurs only in `root_command.adb:4742, 4746` and `aclida_cli.pot:439`; `condition of the rule` only in `root_command.adb:4759-4764` and `aclida_cli.pot:1059`. | New test (`Test_Value_Condition_Without_Target_States_Condition_First`: option `--age`, rule `--age < 18` with a bare `Fail`, run `app --age 5`). Message line: `error: the combination of '--age' is not allowed` → `error: when '--age' < '18', the command line is not allowed`. The line `= note: condition of the rule: '--age' < '18'` disappears (the condition is now in the message). The span lines follow the sibling `when …` messages (`aclida_constraint_diagnostics_tests.adb:711`); the test pins them. | remove `msgctxt "error" msgid "the combination of {0} is not allowed"`; remove `msgctxt "note" msgid "condition of the rule: {0}"`; add `msgctxt "error" msgid "when {0}, the command line is not allowed"` |
| D-e, neighbours that **must not change** | `options {0} cannot be used together`: `aclida_constraint_diagnostics_tests.adb:286, 815, 852, 1123, 1183, 1198, 1329, 1390`; `aclida_constraint_shapes_tests.adb:281`; `aclida_constraint_introspection_tests.adb:250, 270`; scenarios `relationships_demo.md:68, 91, 161`, `showcase_app.md:160, 249`. | none | none |
| D-g | **None for a positional.** Options and flags keep their text: `tests/golden/root_run.golden:12, 20` (`warning: option '--größe' is deprecated`), `aclida_run_core_tests.adb:206`, `aclida_application_diagnostics_tests.adb:208`, scenario `validation_app.md:102`. The text grep lists every assertion of the msgid, and none involves a positional (the `Is_Deprecated => True` aggregates of the type and help tests render help, not this warning). The docgen goldens that say `is deprecated` (`libs/docgen/test-data/goldens/{man,markdown}/showcase_app/*`, `dumps/showcase_app.json:1347`) are the example's own rule message, not this msgid. | New test (`Test_Deprecated_Positional_Warns_Argument`: positional `file`, deprecated with message `use --input`, run `app data.txt`). `warning: option 'data.txt' is deprecated` → `warning: argument 'file' is deprecated`; `= note: use --input` unchanged; the secondary span stays under `data.txt`. | add `msgctxt "warning" msgid "argument {0} is deprecated"`. **Keep** `option {0} is deprecated` (`:1218`, still used by options and flags) and `command '{0}' is deprecated` (`:1213`). |
| D-k | **None.** No scenario and no test runs an empty word after a command with sub-commands: the five `Occ.Argv ("")` calls (`aclida_captured_run_tests.adb:1259-1380`) build an **empty vector**, not an empty word (`aclida_occurrence_test_support.adb:227-243` splits on spaces and drops empty pieces). | New test builds the vector with an explicit empty element (`Str_Vec.Append (V, +"")`), root with one sub-command, run: `error: unknown command ''` (suggestions or the `to list the commands, run 'app --help'` hint, usage code) instead of the run proceeding with the empty word. | **none**: `unknown command '{0}'` (`:743`) is reused. Only the `#:` references of the file shift. |
| D-h | The three AUnit tests of §C.1 (`aclida_level_classification_tests.adb:136-146` and `:445-453`, `aclida_option_level_binding_tests.adb:444`); full inventory §C.1.2. No scenario pins `sub --version` for an undefined option; `package_manager_app.md:80-102` pins the **user-defined** `install --version` (unchanged). Help, completion and dump already root-only (§C.1); the docgen goldens show `-V, --version` on root pages only (`{man,markdown}/{showcase_app,doc_producer_demo,hello_world}`). | `sub --version` (no user `--version` visible at that level): stdout `app 1.0`, exit 0 → exit usage code with `error: unknown option '--version'` (existing msgid `unknown option '{0}'`). | none |

**Net catalogue change for the three lots:** two removals (`the combination of {0} is not allowed`, `condition of the rule: {0}`), two additions (`when {0}, the command line is not allowed`, `argument {0} is deprecated`), no change for D-k. The study's first revision said "D-k new msgid" and "D-g old msgid retired": both were wrong.

---

## D. Public API changes (P7e)

Contract kind for each item: run-time (checked under `-gnata`, no AoRTE claim) unless stated. Every retained contract has a public-path test (§C, §B).

| API | Change | Contract kind | Test | Reference practice | Status |
|---|---|---|---|---|---|
| `Add_Dump_Hook` (`command-serialization.ads:587`) | Pre: `Command_Id = No_Command or else Natural (Command_Id) <= Command_Count` | run-time | new: invalid id → `Assertion_Error` under `-gnata` | none (dump registry is Aclida-specific) | [HUMAN] decided |
| `Get_Engine` (`root_command.ads:294`) | removed | — | tests removed (D-l) | clap, cobra, click: no equivalent | [HUMAN] decided |
| `Set_Mode` (`root_command.ads:204`, body `adb:1493-1498`) | Pre: `Mode /= Mode_Topic` (the procedure only ever targets the root command) | run-time (Root_Command is Off) | rewritten topic test: `Assertion_Error` under `-gnata` (kept as the contract test); the contract is written in `docs/guide/reference/api-command.md:75` (§ Mode) with the `-gnata` caveat of Q7 | clap has no topic mode; cobra's `help` is a command, not a root mode | [HUMAN] decided (chosen by the human; not proof-backed); a different form is proposed in Q9 and stands only if the human supersedes the decision |
| `Set_Options_Format_Config` (`root_command.ads:2052`, body `adb:3467`, explicit raise `:3470`) | keep the explicit `raise Ada.Assertions.Assertion_Error` (no Pre) | — | existing (`aclida_help_pipeline_tests.adb:1685`) | none | Q3 |
| `Is_Valid_Options_Format_Config` (`adb:3418`) | optional subtype Length 0 … 16 | type-level | existing | — | Q3 (only if the human wants the subtype) |
| `Add_Argument` / `Add_Flag` / `Add_Option` (root and per-command) | silent drop today; the chosen behaviour (Q1) changes the signature or the contract | depends on Q1 | new for the 71st registration | clap/cobra/click: no registration cap found in the verified framework code (§F Q1) | Q1 |
| `Aclida.CLI.Hooks`: `Hook_Entry`, `Hooks_Equal`, `Hook_Vectors` (instance, hence `Append` / `Insert` / `Element` / `Contains` / `Find` ...), discriminant of `Hook_Vector` | **removed** from the public spec; `Hook_Vector` becomes a private type | type-level (privacy) | existing registration, order and `Is_Global_Hook_Registered_In_Vector` tests; one new (§B.2.1) | not applicable: the named-point registry is Aclida-specific (cobra's `PreRun` family are plain function fields of `Command`) | Q8 |
| `Aclida.CLI.Hooks`: `Empty_Hook_Vector`, `Hook_Total_Count`, `Hook_Summary` / `Hook_Summary_At` | **added** (replace the `Hook_Vectors` uses of `Execution`, `Root_Command`, the tests) | run-time `Pre` on `Hook_Summary_At` (Off caller only) | dump tests (existing) | — | Q8 |
| `To_Handle` of `Hook_Handle.Callbacks`, `Legacy_Pre_Hook_Handle.Callbacks`, `Legacy_Post_Hook_Handle.Callbacks` | `Post => not Is_Null (Result)` (trusted, boundary B-CB-1; body Off) | trusted, checked under `-gnata` | covered by every registration test | — | recorded in `boundaries.md` in P7e-4a |
| `Set_Conflict_Strategy`, others | none | — | — | — | — |

`.pot` (gettext msgids), resolved in §C.3: D-e two removed and one added, D-g one added (the option msgid stays), D-k none; D-b and D-i to check (Q5). The catalogue is regenerated by `tools/i18n_extract/scripts/regen_pot.sh` (there is no `gmake` target) and checked by `regen_pot.sh --check` (the CI step): every lot that moves a line of `root_command.adb` runs the regeneration.

Golden impact, resolved in §C.3: **no golden file, scenario or fixture changes for D-e, D-g or D-k**: nothing pins the old text, the new behaviour is pinned by new tests. For D-h three AUnit tests change (§C.1); no scenario or golden does (§C.1.2).

---

## E. Sub-lots (P7e-0 … P7e-15)

Standard gate for each sub-lot:
1. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`: RC 0, 0 failed assertions.
2. Backends: `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` (and `standard`) when string code is touched.
3. `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli COVERAGE_FILES=<touched base names>`: 0 new violations on touched files.
4. SPARK On units touched (execution_machine, hooks, execution): `gmake prove-unit UNIT=libs/cli/src/<file>.ads` and `.adb` for each touched unit, then `gmake prove-diff CRATE=cli` (NEW 0; the crate names are the directories under `libs/`, `tools/prove.sh --help`; baseline `tools/proof_baseline/cli.txt`). `prove-diff` reads the capture left by `prove.sh`; a partial capture reports NEW findings but not FIXED ones, so a full `gmake prove PROVE_ARGS=cli` (the `prove` target passes `PROVE_ARGS` to `tools/prove.sh`) runs once at the end of the SPARK lots (P7e-4b, P7e-6). A proof-baseline change is a human decision.
5. `gmake validate-reqs` and `gmake trace-check` (RC 0). `validate-reqs` runs `migration-check`, which re-renders `docs/requirements-migration-map.md` from the corpus (status and `meta.decision` columns): any lot that edits a requirement commits the regenerated map (P7e-4a, 4b, 8, 9, 11, 12, 13).
6. Behaviour changes: `gmake e2e` (bbt).
7. Any lot that moves a line of `aclida-cli-commands-root_command.adb` or changes a msgid: `tools/i18n_extract/scripts/regen_pot.sh`, then `regen_pot.sh --check` (RC 0).
8. Any lot that changes the public API or an observable behaviour adds its entry under `CHANGELOG.md` `## [Unreleased]` (`### Changed`, `### Removed` or `### Fixed`), without `!` or `BREAKING CHANGE` markers (pre-release rule, AGENTS.md), and updates the public reference that documents the item (`docs/guide/reference/*.md`). Lots concerned: P7e-3 (`Add_Dump_Hook` Pre), P7e-4a (hook registry private, `Hooks_Equal` removed), P7e-4b (empty translation → default text), P7e-8 (`Get_Engine` removed, `Set_Mode` contract), P7e-9 (absent option involved), P7e-10, P7e-11 (spans, condition wording), P7e-12 (positional deprecation text, version requests root-only), P7e-13 (empty word), P7e-15 (capacity, per Q1).

| Sub-lot | Scope | Gate additions | Est. |
|---|---|---|---|
| P7e-0 | Classify every root_command non-exempted row at HEAD (U / R / DECISION) and list the eight `when others` blocks. Doc only (`workflow/track2-p7e/root-classification.md`). The golden inventory, the `prove` syntax and the catalogue command are **already resolved** (§C.3, §E gates). | standard (no code) | 0.5 d |
| P7e-1 | Serialization type-level rows r1, r2, r11, r12, r16. Off unit: no proof VC. Boolean arm stays. | standard + 3 backends (string code) | 1 d |
| P7e-2 | Serialization run-time-contract rows r3, r4, r5, r13, r15, each with its public-path test. | standard + coverage (scoped) | 1 d |
| P7e-3 | `Add_Dump_Hook` Pre (r17) + invalid-id test + doc. | standard + e2e (dump) | 0.5 d |
| P7e-4a | Hook registry, step 0 and encapsulation (§B.2.1): spike on the exact `hooks.ads` (private `Hook_Vector`, discriminated entry with a default, predefined `=` in the formal-vector instance; stop and ask if SPARK rejects the predefined `=`); private type, `Empty_Hook_Vector` / `Hook_Total_Count` / `Hook_Summary_At`; `Execution` (ads 137, 258; adb 75), `Root_Command` (adb 1575, 9732-9736), the tests (183, 1106-1155) and comments; `To_Handle` Posts and the `boundaries.md` B-CB-1 line; delete `Hooks_Equal` and its test; rewrite llr_3_hooks.15 / .17; docs of §B.2.1; ADR-0042 amendment. Needs Q8. | standard + prove-unit / prove-diff (hooks, execution) + validate-reqs + trace-check + `migration-check` regenerated | 1.5 d |
| P7e-4b | Hooks, skip and guards: `Hook_Kind` and `case E.Kind` in `Invoke_Hook_Entry`; delete the three-null skip (`adb:348-353`); F2c clause replaced by `E.Kind = Named_Hook` plus the new legacy-entry test; F2b gettext rule (location per Q4), llr_16_i18n.3 amended; re-measure `hooks.adb` / `hooks.ads` (rows 350, 352, 382-418, 458-459 and the four at 293 all at 0). Needs Q4. | standard + 3 backends + prove-diff (NEW 0) + full prove of crate `cli` + validate-reqs + coverage (hooks files) | 1 d |
| P7e-5 | Machine r1: `Apply_Record_Failure` Pre (two conjuncts), `Record_Raised` Pre, branch `:= True`. | standard + prove-diff (machine) + coverage (machine files) | 0.5 d |
| P7e-6 | Machine r2: `Wait_Consistent` invariant (§B.3 r2), Post/Pre additions at the write sites, merged Pre_Hooks/Post_Hooks arm with `Hook_Point_Of`. | standard + prove-diff (NEW 0; any NEW unproved is a human decision) + coverage (machine) | 1.5 d |
| P7e-7 | Machine r3: spike (does gnatcov count a ghost function used only in contracts under `-gnata`?), then the chosen construct (Q2). | coverage (machine files) | 0.5 d |
| P7e-8 | Root API: remove `Get_Engine` (D-l) with llr_1_cmd.61, its test and the doc lines of §C D-l (ADR-0013 dated amendment); `Set_Mode` contract (D-j: the decided Pre, or the form of Q9 if the human supersedes it) with the rewritten contract test and the `api-command.md` § Mode text; branch removal (`adb:7547-7548`). Needs Q7. | standard + e2e + validate-reqs (map regenerated; numbering gap accepted) + CHANGELOG | 0.5 d |
| P7e-9 | Typed D-i (+ Q6): LLR amend + end-to-end test. | standard + coverage (typed) | 0.5 d |
| P7e-10 | Root D-a, D-b, D-f: exit codes and recorded order, exact tests. | standard + e2e (exit codes) | 1 d |
| P7e-11 | Root D-c, D-d, D-e (spans, condition wording), llr_15_diagnostics.7 and llr_9_val.17 amendments, exact tests, `.pot`. | standard + `.pot` + 3 backends | 1 d |
| P7e-12 | Root D-g (positional msgid and name, §C.3) and D-h (the four coordinated changes of §C.1: early-exit mask, parser classification, Step 7.5 clause, did-you-mean candidates of `Visible_Option_Names` with its three tests; flip **all three** tests of §C.1 (`Test_Builtin_Version_At_Sub_Level`, `Check ("sub --version")` of `Test_AC14_Builtins_In_Scope_Everywhere`, the `grp leaf --version` block of `Test_Global_Flags_Around_Nested_Sub_Commands`), the requirement amendments of §C.1.1 (llr_8_parse.15 last bullet, llr_8_parse.41, llr_1_cmd.58 text aligned, `approved` → `implemented` with verification `test`), the test comments and titles of §C.1.2 class **text**; new tests of §C.1: `sub -V`, nested `grp leaf -V` and `sub sub2 --version`, root user `-V` flag inheritable and not inheritable, user flag `--version` at a sub-command, bundled `sub -qV`, root-level `app --version sub`, Permissive `sub --version`). `.pot`. CHANGELOG (`### Changed`: a sub-command no longer answers `--version` / `-V`: there they bind to a user declaration visible at that level, inheritance included, and are unknown options otherwise; `### Fixed`: a deprecated positional names the argument). | standard + `.pot` + e2e + 3 backends + validate-reqs (map rows 351, 369, 931 regenerated) + trace-check | 2.5 d |
| P7e-13 | Root D-k: new LLR, one-line condition change (`adb:7580`), exact test (vector with an explicit empty element, §C.3). Catalogue references only. | standard + `regen_pot.sh --check` | 0.5 d |
| P7e-14 | Root null-root / provider-null / Example_At / spellings (F5b, F5c, F5f, F5g) per P7e-0. | standard + coverage (scoped) | 1-1.5 d |
| P7e-15 | Capacity (F5d, after Q1) and the eight `when others` blocks (after the human's block decisions, §B.5). | standard + coverage (scoped) | 1-2 d |

Order and dependencies. Sub-lots run one after the other (one agent, one worktree). P7e-4a touches `root_command.adb` (two sites) and `execution.ads/adb`, so it comes before every root lot (P7e-8 to P7e-15) to avoid reference drift. P7e-5, P7e-6 and P7e-7 (machine) are independent of hooks and of root; P7e-5 comes before P7e-6 (r2 builds on the Pre of r1). P7e-2 holds r5 and r15 together. Question gates: Q8 before P7e-4a; Q4 before P7e-4b; Q7 before P7e-3 and P7e-8; Q9 (optional, the Pre stands without an answer) before P7e-8; Q6 before P7e-9; Q5 per lot; Q2 answered by the spike of P7e-7; Q1, Q3 and the §B.5 block decisions before P7e-15.

Estimated total: **16-17.5 Haiku-days** including gates, the sum of the column above, checkable: 0.5 (P7e-0) + 1 (1) + 1 (2) + 0.5 (3) + 1.5 (4a) + 1 (4b) + 0.5 (5) + 1.5 (6) + 0.5 (7) + 0.5 (8) + 0.5 (9) + 1 (10) + 1 (11) + 2.5 (12) + 0.5 (13) = 14, plus P7e-14 (1-1.5) and P7e-15 (1-2) = 16 to 17.5. (The previous revision said 15.5-17; P7e-12 grew by 0.5 d with the §C.1.1 amendments and the added version tests. The first draft said 12-15, which did not match its own table.)

### Closing sequence of KI-048

1. `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli`, then `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` green, unrestricted, no regression (the four machine rows at 0). Same run: `gmake prove PROVE_ARGS=cli` then `gmake prove-diff CRATE=cli` with NEW 0 (FIXED findings, if any, are a separate human decision on `tools/proof_baseline/cli.txt`); `gmake e2e E2E_ARGS=--all-backends`; `regen_pot.sh --check`; `gmake validate-reqs`; `gmake trace-check`.
2. `gmake coverage-baseline-update` in a **separate** commit (`chore(coverage): ratchet baseline after KI-048 P7e`): improvements only, no RESET, no `--allow-regressions`.
3. Close KI-048 in `docs/known-issues.md`, with the commit range.
4. Update `STATUS.md`.
5. `gmake ci-local-fast`: green.
6. Push: **ask the human** (outward-facing).

---

## F. Open questions for the human

Answered and removed from this list: the SPARK status of root_command (fact, A.5; Track 3 out of scope); the Boolean arm (answered, §0.1); `Add_Dump_Hook` Pre (decided, §0.1); the Xcov alternatives (removed: design-out only; the `when others` exemption is the only one, §B.5); the golden inventory (resolved, §C.3); the catalogue and `prove` syntax (resolved, §E gates). Open: Q1 to Q9.

**Q1 — capacity: silent drop, Result, or Pre?** [HEAD] `Add_Argument` / `Add_Flag` / `Add_Option` (root and per-command, `root_command.adb:1653-1683`, `1843-1875`) do nothing when `Count >= 70` (`Max_Custom_Args`, `.ads:2227`). A user who registers a 71st option loses it with no diagnostic: a silent data loss in the public API, which is a defect in its own right.
- (a) Result error: the add procedure returns an error (`Aclida.Results`), a reachable branch with a test. Signature change.
- (b) Pre: a run-time contract; a 71st registration fails with `Assertion_Error`. `-gnata` is on in every build of this crate (§B rules), so the failure is not limited to debug builds; it silently disappears only for a client that forces `-gnatp`.
- (c) Keep the silent drop: no change; it stays a defect.
- (d) Lift the cap (bounded storage sized from the real need).
- Framework evidence (grep only, so a weak claim): a grep of clap's `clap_builder/src/builder/arg.rs` and `command.rs` for `max`, `limit`, `too many` finds only doc comments, no argument-count cap; a grep of cobra's `*.go` and click's tree for `max_args`, `MAX_ARGS`, `maxArgs`, `too many arguments` finds none. Not an exhaustive review of the frameworks. Recommendation: (a), or (d) if the 70 cap is not a product rule. The 70 value is the human's to confirm.

**Q2 — does gnatcov count a Ghost function used only in contracts?** [HEAD] `Well_Formed` rows `.ads:241, 243` are contract-only and are evaluated at run time under `-gnata` (Pre of `Chain_Next`, `.ads:360, 391, 409`). Spike in P7e-7. Options: (a) ghost function, if gnatcov then drops it; (b) the invariant as a `Type_Invariant` so no run-time predicate exists; (c) a proved postcondition removing the two terms. Recommendation: spike first; the decision follows the result.

**Q3 — `Set_Options_Format_Config`: explicit raise or Pre?** [HEAD] The body raises `Assertion_Error` explicitly (`adb:3470`). A Pre would be suppressed under `-gnatp`; the explicit raise is not. Options: (a) keep the explicit raise (no change); (b) Pre; (c) Result. Recommendation: (a) until the Result policy of Q1 is decided, then align.

**Q4 — where does the gettext empty-translation rule live?** [HEAD] The seam has four entry points: `Tr`, `Tr_Template`, `Tr_Template_ST` and `Tr_Text` (`aclida-cli-i18n-call_sites.ads:86, 103, 110, 154`). Options: (a) one internal translate step that all four call, so "an empty translation is not a translation: the default is used" holds for every message (llr_16_i18n.3 is general; recommended); the visible effect is that a translator returning `""` now yields the default instead of an empty message, everywhere; (b) hooks only, in `Default_Hook_Error_Message` (`adb:242-254`, Off): smaller, but the same translator then behaves differently for hook text and for every other message. The human's rule of 2026-11-22 reads as (a) ("gettext rule applied once at the Off boundary"); the question is only whether the one place is the seam or the hook helper. Confirm before P7e-4b.

**Q5 — msgid churn for D-b and D-i.** Do the joined D-b text and the D-i involvement text reuse existing msgids (no `.pot` change), or do they need new ones? Confirm when each lot is written.

**Q6 — the comparison condition (`typed_constraints.adb:308`).** The same absent-option guard as line 322. Options: (a) apply D-i to both (recommended: one rule, one LLR); (b) range only. Confirm before P7e-9.

**Q7 — policy for public run-time contracts (premise corrected in revision 2).** The first draft assumed that a release build runs without `-gnata`. [HEAD] it does not: `libs/cli/aclida_cli.gpr:75` and `:78` put `-gnata` in the switches of both coverage modes, and `Build_Mode` (`:53-54`) is declared but never read, so a Pre of a public Off-unit subprogram (`Set_Mode (Root, Mode_Topic)`, D-j; `Add_Dump_Hook`, §D) is checked in every build of the crate, release included. It is unchecked only for a client project that forces `-gnatp` or an `Assertion_Policy (Ignore)`. Options: (a) accept: a run-time contract, written in the public reference, with a public-path test under `-gnata`; precedent: clap runs its builder checks (`assert_app`) only under `#[cfg(debug_assertions)]` (`existing/frameworks/clap/clap_builder/src/builder/command.rs:33-34`, `debug_asserts.rs`), a weaker guarantee than ours; (b) validate at the public entry point and return an error (Result), as Q1(a) would do for capacity. Recommendation: (a) for the two decided contracts, with the `-gnata` fact and the client caveat written in the API doc; (b) as the rule for any future public entry point that a user can misuse. If the human later gives `release` its own switches (the `Build_Mode` variable suggests that was once intended), this question returns. Confirm before P7e-3 and P7e-8.

**Q8 — the hook registry (P1 of Terra r2).** [HEAD] Hook_Entry, Hook_Vectors and the payload handles are public, so the three-null skip (`hooks.adb:348-353`) is reachable through the public API and cannot simply be deleted (§B.2.1). A sound design-out exists: close the registry (private `Hook_Vector`, private discriminated entry, constructors only, no public equality), at about +1 d (P7e-4a + P7e-4b, 2.5 d instead of 1.5 d). It removes public API: `Hook_Entry`, `Hooks_Equal`, the `Hook_Vectors` instance and the discriminant of `Hook_Vector`, and rewrites llr_3_hooks.15 and .17. Options:
- (a) **Close the registry, correct by construction** (recommended). The "no entry without a hook" fact rests on privacy, the `not null` constructor parameters and the trusted `To_Handle` Post (boundary B-CB-1), not on a proof; the only consumer of a handle is Off (`Invoke_Hook_Entry`), so a proof would add no AoRTE claim.
- (b) (a) plus a `Type_Invariant` on `Hook_Vector` stating that every stored entry has a non-null payload, so the fact is proved. Proof risk through `Insert` (a quantified invariant over a formal vector); +1 to 1.5 d; any unproved check is a human decision.
- (c) Keep the registry public and cover the skip with a test that appends an all-null entry. The guard stays: defensive code under the human's SPARK rule; listed only for completeness.
- If the P7e-4a spike shows that SPARK rejects the predefined `=` on the private entry in the formal-vector instance, the lot stops and returns here: the fallback (an Off equality helper, ADR-0042) puts four uncoverable rows back.
Confirm before P7e-4a.

**Q9 — PROPOSAL TO SUPERSEDE decision D-j's form (Pre → range subtype).** This is not a question about the recorded decision; it proposes to replace its form, and **without a new human decision the Pre stands** (§0.2 D-j, §D, P7e-8 as written).
- **Decided form:** `Set_Mode (Root, Mode)` gets `Pre => Mode /= Mode_Topic` (root cannot be a topic). The procedure only ever targets the root command.
- **Proposed form:** the parameter of `Set_Mode` gets the range subtype `Aclida.CLI.Command.Command_Mode range Mode_Normal .. Mode_Hybrid` (`Mode_Topic` is the last literal, `aclida-cli-command.ads:98-103`), and no Pre.
- **Difference in failure semantics.** Pre: `Assertion_Error`. Subtype: `Constraint_Error` from the range check. Both are checked in every build of this crate (`-gnata` is unconditional, `aclida_cli.gpr:75,78`; range checks are on by default); what a client's own check-suppression switches do to either is not claimed. With the subtype, GNAT also rejects a **static** `Set_Mode (App, Mode_Topic)` at compile time (an error under the crate's `-gnatwe`, for code built with that switch); with the Pre the same call is a run-time error. A dynamic value behaves alike under both.
- **Test impact.** The contract test of D-j (rewritten from `Test_Root_Topic_Without_Handler_Is_Not_An_Error`, §C D-j) asserts `Assertion_Error` for the Pre and `Constraint_Error` for the subtype, and with the subtype it must pass the mode through a variable (a static literal does not compile). One test either way; no other test changes.
- **Reference practice:** clap and cobra have no root topic mode (§D), so there is no precedent to cite.
- **P7e-8 does not depend on the answer:** the sub-lot table, its estimate (0.5 d) and its gates are the same for both forms; only the declaration and the one assertion differ. P7e-8 implements the Pre unless the human has superseded it before the lot starts.

---

## Gates run for this study

- `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli`: run at HEAD 696d601b, red with the two machine regressions. Log `/tmp/p7e-cov.log` (not committed).
- Read and grepped in revision 1: `execution_machine.ads` 100-116, 186-240, 238-280 (Well_Formed); `execution_machine.adb` 1-22, 20-110, 109-149, 140-165, 152-165, 177-206, 209-240, 256-300; `hooks.ads` 240-300; `hooks.adb` 1-200, 330-468; `root_command.adb` 1255-1290, 1645-1690, 1838-1880, 3880-3935; `aclida_level_classification_tests.adb` 95-175; `docs/proof/boundaries.md` 148-162; `docs/plans/2026-11-22-road-to-1.0.0.md` (T3 table).
- Read and grepped in revision 2 (all at HEAD): `hooks.ads` 60-420; `hooks.adb` 20-200, 320-466; `hook_handle.ads`, `hook_handle-callbacks.ads`, the legacy handle packages (To_Handle); `execution.ads` 100-265, `execution.adb` 60-95; `root_command.adb` 1255-1330, 1493-1580, 2745-2765, 3868-3945, 4560-4790, 4950-5075, 5528-5550, 7535-7625, 7815-7935, 8105-8215, 9715-9740; `command-serialization.adb` (the 22 cited lines); `help-builder.adb` 690-730, `completion-engine.adb` 395-415; `typed_constraints.adb` 308, 322; `aclida_cli_hooks_tests.adb` 797-850, 2368-2400; `aclida_option_level_binding_tests.adb` 405-495; `aclida_level_classification_tests.adb`; `aclida_occurrence_test_support.adb` 227-243; `aclida_help_layout_tests.adb` 770-795; `aclida_constraint_diagnostics_tests.adb` 505-560; `libs/cli/aclida_cli.gpr` 50-110, `config/aclida_cli_config.gpr`; `requirements/llr/llr_3_hooks.yaml` 453-550, `llr_1_cmd.yaml` 1245-1260, `llr_8_parse.yaml` 817-835, `llr_12_help.yaml` 365-390; `docs/proof/boundaries.md` 1-60; `libs/cli/po/aclida_cli.pot` (the cited msgids); `tools/prove.sh --help`, `tools/prove_diff.sh`, `Makefile` targets (`prove-unit`, `prove-diff`, `coverage-baseline-update`), `tools/run_e2e.sh`, `tools/i18n_extract/scripts/regen_pot.sh`; `existing/frameworks/cobra/args_test.go` 390-398 and `clap/clap_builder/src/builder/command.rs` 30-36 (main checkout). Exhaustive `grep -rn` of `Hook_Entry`, `Hook_Vectors`, `Hook_Vector`, `Hooks_Equal` over `libs/`, `docs/`, `requirements/`, `tools/`, `engine/`; of the D-e, D-g, D-k and D-h texts over the trees listed in §C.3.
- Read and grepped in revision 4 (all at HEAD 5fe345f9): `requirements/llr/llr_8_parse.yaml` 280-330, 777-837; `llr_1_cmd.yaml` 91-130, 195-320, 1215-1300; `hlr_1_cli_commands.yaml` 20-32; `llr_7_exit_codes.yaml` 490-500; `llr_12_help.yaml` 890-900; `llr_13_help_topics.yaml` 228-250; `root_command.adb` 1255-1288, 3883-3927, 4954-4967, 5019-5070, 7545-7549, 7904-7908; `help-builder.adb` 770-776; `aclida_command_serialization_tests.adb` 2439-2475; `aclida_level_classification_tests.adb` 98-147, 380-470; `aclida_option_level_binding_tests.adb` 423-492; `aclida_run_core_tests.adb` 385-430; `aclida_command_options_tests.adb` 112-130; `aclida_cli_parsing_parser_tests.adb` 240-257; the docgen options tests and the example scenarios of §C.1.2; `docs/adr/0030` 225-233, `docs/guide/reference/api-command.md` 33-80, `docs/guide/reference/api-exit-codes.md` 78-84, `docs/architecture/04-runtime-view.md` 8-24; `Makefile` 326-340 (`validate-reqs`, `migration-check`); `CHANGELOG.md` 1-40. The repo-wide grep of §C.1.2.
- Read and grepped in revision 5 (HEAD 8a5251ad, `libs/cli/src` unchanged): `root_command.adb` 908-944 (`Visible_Option_Names`), 3828-3855 (`Builtin_Shadowed`), 7028-7038, 7095-7106, 7274-7275, 7316-7320, 7379-7384, 7480-7496; `llr_15_diagnostics.yaml` 205-241; the 38 BBT files, every tracked `alire.toml` and `CHANGELOG.md` 1-40, 266-361, with the commands of §C.1.2.
- Not done (study only): no build, no proof, no spike. Every [SKETCH] is a step-0 of its sub-lot; the P7e-4a spike (private vector, discriminated entry with a default, predefined `=` in the formal-vector instance) is the one that can send the lot back to Q8.
- No production code, no test, no baseline changed.
