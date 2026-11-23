# KI-048 P7e — design-out study (revision 1)

Status: DRAFT 2, revision round 1 (Terra r1 findings applied). Study only: no production code, no tests, no baseline change.
Base: `main` 696d601b. `libs/cli/src` unchanged since 3ded8c76 (`git diff 3ded8c76 HEAD -- libs/cli/src` is empty), so the P7d line numbers are valid at HEAD unless marked [inv].

Evidence tags:
- **[HEAD]** read or grepped in this worktree, or in the current gnatcov XML.
- **[inv]** carried from `workflow/track2-p7d/*.md` (P7d inventory, measured before L1/L2). Re-check in the sub-lot that touches the row.
- **[SKETCH]** a design direction whose exact form is fixed in the named sub-lot (the code was not yet read line by line for that row).
- **[HUMAN]** a decision already taken by the human; not reopened here.

Method: Serena resolves Ada symbols (`find_symbol`) but `find_referencing_symbols` returns nothing for Ada names; caller lists come from `ctx_search` over `libs/cli` (text match, capped; counts are a floor).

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
| 2026-11-23 | Deprecated positional warns "argument '<name>' is deprecated" (extend llr_15_diagnostics.12; msgid fixed in P7e; test). Version request is ROOT ONLY: sub `-V` / `--version` = unknown option unless user-defined (LLR + test; align code in P7e). `--version` output LLR → LLR lot. Dead `Character'Val(0)` help-short guard → P7e. | D-g, D-h, §B.4. |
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

hooks.ads: 4 rows, all MC/DC at line 293 (`Hooks_Equal`, `Left.Legacy_Post = Right.Legacy_Post` clause) [HEAD]. These are at the baseline, but the Hook_Entry change in §B.2 rewrites `Hooks_Equal`, so they must be re-measured in P7e-4.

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
- A **run-time contract** is a Pre/Post checked under `-gnata` (debug and test builds). It is not proof-backed and gives no AoRTE claim. Every retained run-time contract needs a **public-path test** that drives the contract through the public API (the over-claim rule).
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
| r4 | 525 | Holder placeholder: the loop condition's second term is fixed by a Pre on the holder (name is not all dashes), so the MC/DC pair cannot be formed. [SKETCH: exact Pre fixed in P7e-2 after reading the holder code.] | run-time contract | a long option name made of dashes only, through the public parse (the path that calls the holder). | |
| r5 | 657 (×2) | Command_Path step cap: the registry's depth is bounded at registration; a Pre on the recursive helper `Steps <= Cmd.Max_Path_Depth`, and the depth bound as a Pre on the registration procedure. [SKETCH] | run-time contract | a command at maximum depth through the public `Run` (the path that walks it). | |
| r13 | 1665 | `Child < Index`: children are appended after their parent by the builders. A Pre on the attach operation (child index greater than parent index). [SKETCH] | run-time contract | a rule tree built through the public builders in order (existing) and the attach Pre by a wrong-order call (checked under `-gnata`). | |
| r15 | 2020 | Cycle guard `not Visited (Child)`: a Pre on command registration (child id greater than parent id), so the registry is acyclic by construction and the `Visited` term disappears. [SKETCH] | run-time contract | registration through the public API in parent-first order (existing) | |
| r17 | 2310 | `Add_Dump_Hook` Pre: `Command_Id = No_Command or else Natural (Command_Id) <= Command_Count` [HUMAN, decided]. | run-time contract | a call with an id past `Command_Count` through the public `Add_Dump_Hook`: `Assertion_Error` under `-gnata` (new test; the existing tests at `aclida_command_serialization_tests.adb:1167-1168` use valid ids). | Public API change (§D). |

Rows covered: 184/192 (r1), 909/1017/1031/1040/1045/1360/1902 (r2), 377 (r3), 525 (r4), 657 (r5), 1555-1557 (r11), 1621-1646 (r12), 1665 (r13), 2020 (r15), 2252/2265 (r16), 2310 (r17).

### B.2 hooks (F2, SPARK On spec and body; three Off subprograms)

**F2a, three-null skip (350, 352).** The discriminated-entry design (§B.2.1) removes the skip: an entry with no handle cannot be built.

**F2b, four `Length = 0` guards (382-418).** The gettext rule [HUMAN, 2026-11-22] is applied once at the Off boundary: an empty translation is replaced by the default text. `Default_Hook_Error_Message` (`adb:242-254`, Off) returns the non-empty default, and the four guards and their assignments are dropped. `Rejection_Text` (`adb:287-300`) keeps its own empty test (line 296) because it is reachable and covered. Amend **llr_16_i18n.3** (an empty translation is not a translation: the default text is used). Where the rule lives (Tr_Template or Default_Hook_Error_Message only): Q4.

**F2c, redundant clause (459).** `Hook_Procedure` is `not null access` (`hooks.ads:252`), so `Handle = Hook_Handle.Callbacks.To_Handle (Hook)` (`adb:450`) already implies a non-null entry. The clause `not Is_Null (E.Hook)` is dropped. With the discriminated entry (§B.2.1) the clause is replaced by the kind test.

#### B.2.1 Discriminated Hook_Entry: every impacted site

The plan: `type Hook_Entry (Kind : Hook_Kind := Named) is record` with `Command_Id`, `Priority`, `Hook_Point` common, and a variant part: `Named` carries `Hook : Hook_Handle.Handle` (non-null by construction), `Legacy_Pre` carries `Legacy_Pre_Hook_Handle.Handle`, `Legacy_Post` carries `Legacy_Post_Hook_Handle.Handle`. The default discriminant makes the subtype definite (RM 3.7), which the SPARK formal vector needs for an element type [SKETCH: confirm by compiling in P7e-4].

Impacted code, by location [HEAD]:

| Site | What changes | Proof consequence | Test consequence |
|---|---|---|---|
| `hooks.ads:268-278` (type `Hook_Entry`) | discriminated record, three handles removed from the common part | SPARK On; discriminant checks on each variant access (VCs, proved by the guard that dominates them) | none directly |
| `hooks.ads:287-293` (`Hooks_Equal`, expression function) | compares Kind, then the payload of the active variant (`case`, no `Is_Null`) | SPARK On; new decisions for the two legacy variants | `Test_Hooks_Equal_Compares_Access_Field` (`aclida_cli_hooks_tests.adb:1106-1143`) covers Named only; legacy-pair tests needed for the new decisions, or the 4 rows at 293 persist |
| `hooks.ads:295-298` (`Hook_Vectors` formal instance, `"=" => Hooks_Equal`) | unchanged text; element type now discriminated | the formal container instantiation is SPARK On: check it compiles and is proved | none |
| `hooks.adb:42-70` (`Insert_Hook_Entry`) | uses `Priority`, `Command_Id`, `Hook_Point` only | proof unchanged | none |
| `hooks.adb:73-89` (`Register_Hook_In_Vector`, aggregate `:80-86`) | aggregate with `Kind => Named` | new discriminant check (aggregate) | registration tests (existing) |
| `hooks.adb:98-114` (`Register_Legacy_Pre_Hook_In_Vector`, aggregate `:105-111`) | aggregate with `Kind => Legacy_Pre` | as above | legacy pre tests (existing) |
| `hooks.adb:117-132` (`Register_Legacy_Post_Hook_In_Vector`, aggregate `:123-129`) | aggregate with `Kind => Legacy_Post` | as above | legacy post tests (existing) |
| `hooks.adb:148-200` (`Invoke_Hook_Entry`, **SPARK Off**) | `if not Is_Null (E.Legacy_Pre)` (174), `elsif not Is_Null (E.Legacy_Post)` (182), `else Hook_Handle.Callbacks.Invoke (E.Hook, ...)` (190) become `case E.Kind is` | none (Off) | pre and post short-circuit tests and the named invocation tests (existing); the `Raised` rollback of `:194-198` unchanged |
| `hooks.adb:348-353` (three-null skip in `Execute_Hooks_At_Point`) | removed (F2a) | proof unchanged | none (unreachable) |
| `hooks.adb:447-466` (`Is_Global_Hook_Registered_In_Vector`, C3 at `:458-459`) | `E.Kind = Named and then E.Hook = Handle` replaces `not Is_Null (E.Hook)` | SPARK On; the variant access is guarded | `Test_Global_Registration_Needs_Point_And_Unscoped` (existing); add a query with a legacy entry at the same point (Kind check false) |
| `hooks.adb:435-444` (`Hook_Count_In_Vector`) | none | none | none |
| `root_command.adb:9734-9736` (dump: reads `H.Hook_Point`, `H.Priority`, `H.Command_Id` of `Hook_Vectors.Element`) | none (no handle field read) | none | the dump tests (existing) |
| tests: `aclida_cli_hooks_tests.adb:1106-1143` and any test that builds a `Hook_Entry` aggregate | aggregates and the `Hook_Procedure` checks updated | none | updated in P7e-4 |

Hooks SPARK status after the change: spec On; body On except the three Off subprograms (156, 242-243, 260-262) [HEAD]. Prove-diff risk: the new VCs are discriminant checks dominated by a `case` or an `if Kind = ...` guard, so they should all discharge; any that does not is a NEW unproved check and a human decision.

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
| D-e | msgid `"the combination of {0} is not allowed"` at `root_command.adb:4742` [HEAD] is used when a value-condition rule has no target; bare conditional `Fail` wording at 5051 [inv]. | The message states the condition first; when a target exists, the current forms stay. | llr_9_val.17 (wording decided here) | `Test_Value_Condition_Without_Target_States_Condition_First` | **.pot: new msgid** |
| D-f | Unknown-target error (msgid `"unknown command '{0}'"` at `adb:2757` [HEAD]; span `Help_Word_Loc`, body `adb:4180`) is written before an earlier hook warning; ordering site in `Handle_Help` [inv 2707-2740]. | Write the recorded items in recording order (warning first). | llr_7_exit_codes.19 | `Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order` | none |
| D-g | Deprecated option text `"option {0} is deprecated"` at `adb:8171` [HEAD]; command text at `8139`. The positional path that reuses 8171 is [inv], to verify in P7e-11. | Positional msgid `"argument {0} is deprecated"`. | llr_15_diagnostics.12 (extended to positionals) | `Test_Deprecated_Positional_Warns_Argument` | **.pot: new msgid**; old one retired |
| D-h | `Should_Early_Exit` (`adb:1255-1287` [HEAD]) answers `--version` and `-V` at every level: the loop at `1279-1287` has no level check, and it is called at `adb:3926` for every command. The level-aware blanking at `adb:3886-3895` blanks the token **only when the built-in is shadowed** (user-defined at that level). | See the test plan and the fix below. | llr_1_cmd.58 (stays `approved` until fixed); llr_8_parse.41 AC14 (amend, see below) | see below | none (behaviour); the diagnostic for a sub-command `--version` is the unknown-option text |
| D-i | `typed_constraints.adb:322` (range): `if Is_Present (Self.Option_Ref) then Cond_If.Add (...)`; the same guard at `:308` (comparison, Q6). An absent option is never added to the involvement list [HEAD]. | Add the option regardless of presence (no span: no token). | llr_9_val.4 (involvement); llr_15_diagnostics.7 unchanged (one span per involved argument **with a token**) | `Test_Range_Rule_Absent_Option_Is_Involved` (end-to-end, `Root.Run`) | msgid may change: Q5 |
| D-j | Root in `Mode_Topic`: branch `root_command.adb:7548` (`Mode_Allows_Check := False`, [inv]) and the topic checks at `7511`, `7535-7542` [HEAD]. | Run-time contract on `Set_Mode`: when `Root` is the root command, `Mode /= Mode_Topic` (§D). The branch goes away. | none new (decided; the contract is stated in §D) | the root-topic test added in P7d-L2 (inventory 8524; name to confirm in P7e-8) is **rewritten**, not deleted: it asserts `Assertion_Error` from `Set_Mode (Root, Mode_Topic)` under `-gnata` (contract test kept, per Terra r1) | Public API: `Set_Mode` contract (§D) |
| D-k | Empty first word after a command with sub-commands: `root_command.adb:7580` `if not Is_Empty (First_Arg) and then Element (First_Arg, 1) /= '-'` [HEAD]: an empty word never reaches the unknown-command diagnostic. | Empty word → `unknown command ''` usage error (cobra: `unknown command "x" for "root"`, `existing/frameworks/cobra/args_test.go:395`). Dash-leading stays an option. | new LLR (unknown command, empty word), meta.decision | `Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command` (`app ""`) | **.pot: new msgid** |
| D-l | `Get_Engine` returns by value: `root_command.adb:1534-1537`, spec `.ads:294` [HEAD]. | Remove from the public API. | drop llr_1_cmd.61 and its test | removes `Test_Get_Engine_Holds_Attached_Handler` (`aclida_root_command_branch_tests.adb:298-310`), and the comment at `aclida_captured_run_tests.adb:4724` | Public API removal (§D). Callers: tests only [HEAD, ctx_search] |

### C.1 D-h, fix and test plan (full)

**Current behaviour** [HEAD]:
- `Should_Early_Exit` returns `Show_Version` for any `--version` or `-V` before `--` (`adb:1279-1287`), at every command level.
- At a sub-command level, the level-aware blanking (`adb:3886-3895`) replaces the token by an empty string **only when the built-in is shadowed** by a user-defined option at that level (`Builtin_Shadowed`, `:3888`, `:3893`). So a user-defined `--version` at a sub-command works; an undefined one still reaches `Should_Early_Exit` (because it is not blanked) and prints the root version. That is D-h.

**Fix** (in P7e-12): the early-exit scan must not see sub-command-level `--version` / `-V` tokens; the parser must still see them. Pass `Should_Early_Exit` a mask that blanks **only the version tokens** at levels above 0: `Early_Args (I) := (if Levels (I) > 0 and then (Arg = "--version" or else (Version_Short /= NUL and then Arg = "-" & Version_Short)) then Empty_String else Cmd_Args (I))`. The mask must not touch `--help` / `-h` (their early exit and sub-command help stay as they are) nor `__complete` / `__dump-registry` (the bypass at `Should_Early_Exit` `:1268-1275`). The parser keeps the token, so an undefined sub-command `--version` becomes the unknown-option diagnostic (the existing unknown-option message). **Do not** blank the token in `Cmd_Args` for the parser: that would change the diagnostic text to an empty option.

**Test plan, preserving the user-defined behaviour** (`aclida_level_classification_tests.adb`):
- Keep unchanged: `Test_Sub_Command_Version_Option` (`:98-133`): the attached form `install --version=2.0` and the separate form `install --version 2.0` bind the user option, and `--version` at the root prints the built-in (`:128-131`).
- **Change**: `Test_Builtin_Version_At_Sub_Level` (`:136-146`) asserts that `sub --version` prints the version, with its tag `llr_8_parse.41` ("AC14 (unchanged)"). That is the behaviour D-h reverses. Flip it: `sub --version` on a sub-command with no user-defined `--version` exits with the unknown-option code and prints the unknown-option text; same for `sub -V`. The LLR text AC14 of llr_8_parse.41 must be amended with a `meta.decision` citing the 2026-11-23 decision (the decision already covers it; the LLR has to match).
- Add: `sub -V` (undefined) → unknown option; `sub --version` with a user option at the root only (root user option does not shadow the sub-level built-in) → unknown option.

### C.2 D-i and comparison guard

Q6 asks whether the comparison condition at `typed_constraints.adb:308` gets the same change. Until decided, D-i changes only line 322.

---

## D. Public API changes (P7e)

Contract kind for each item: run-time (checked under `-gnata`, no AoRTE claim) unless stated. Every retained contract has a public-path test (§C, §B).

| API | Change | Contract kind | Test | Reference practice | Status |
|---|---|---|---|---|---|
| `Add_Dump_Hook` (`command-serialization.ads:587`) | Pre: `Command_Id = No_Command or else Natural (Command_Id) <= Command_Count` | run-time | new: invalid id → `Assertion_Error` under `-gnata` | none (dump registry is Aclida-specific) | [HUMAN] decided |
| `Get_Engine` (`root_command.ads:294`) | removed | — | tests removed (D-l) | clap, cobra, click: no equivalent | [HUMAN] decided |
| `Set_Mode` (`root_command.ads:204`, body `adb:1493-1498`) | Pre: when the root command is passed, `Mode /= Mode_Topic` | run-time (Root_Command is Off) | rewritten topic test: `Assertion_Error` under `-gnata` (kept as the contract test) | clap has no topic mode; cobra's `help` is a command, not a root mode | [HUMAN] decided (chosen by the human; not proof-backed) |
| `Set_Options_Format_Config` (`root_command.ads:2052`, body `adb:3467`, explicit raise `:3470`) | keep the explicit `raise Ada.Assertions.Assertion_Error` (no Pre) | — | existing (`aclida_help_pipeline_tests.adb:1685`) | none | Q3 |
| `Is_Valid_Options_Format_Config` (`adb:3418`) | optional subtype Length 0 … 16 | type-level | existing | — | Q3 (only if the human wants the subtype) |
| `Add_Argument` / `Add_Flag` / `Add_Option` (root and per-command) | silent drop today; the chosen behaviour (Q1) changes the signature or the contract | depends on Q1 | new for the 71st registration | clap/cobra/click: no registration cap found in the verified framework code (§F Q1) | Q1 |
| `Set_Conflict_Strategy`, others | none | — | — | — | — |

`.pot` (gettext msgids): D-e (new), D-g (new positional msgid, old retired), D-k (new); D-b, D-i to check (Q5). `.pot` is regenerated when a msgid changes; the gate for each lot runs it (`grep -n pot Makefile` to confirm the target name in P7e-0).

Golden impact: only D-e / D-g / D-k change rendered text; goldens that pin those texts are updated in the same lot (listed in P7e-0).

---

## E. Sub-lots (P7e-0 … P7e-15)

Standard gate for each sub-lot:
1. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`: RC 0, 0 failed assertions.
2. Backends: `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` (and `standard`) when string code is touched.
3. `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli COVERAGE_FILES=<touched base names>`: 0 new violations on touched files.
4. `gmake prove-diff` (NEW 0) for touched SPARK On units (execution_machine, hooks). A proof-baseline change is a human decision. `gmake prove` runs `tools/prove.sh` (PROVE_ARGS); crate-scoped syntax to confirm in P7e-0.
5. `gmake validate-reqs` and `gmake trace-check` (RC 0).
6. Behaviour changes: `gmake e2e` (bbt).

| Sub-lot | Scope | Gate additions | Est. |
|---|---|---|---|
| P7e-0 | Classify every root_command non-exempted row at HEAD (U / R / DECISION); list the eight `when others` blocks; list goldens pinning D-e / D-g / D-k texts; confirm `prove` syntax and `pot` target. Doc only (`workflow/track2-p7e/root-classification.md`). | standard (no code) | 0.5 d |
| P7e-1 | Serialization type-level rows r1, r2, r11, r12, r16. Off unit: no proof VC. Boolean arm stays. | standard + 3 backends (string code) | 1 d |
| P7e-2 | Serialization run-time-contract rows r3, r4, r5, r13, r15, each with its public-path test. | standard + coverage (scoped) | 1 d |
| P7e-3 | `Add_Dump_Hook` Pre (r17) + invalid-id test + doc. | standard + e2e (dump) | 0.5 d |
| P7e-4 | Hooks: discriminated `Hook_Entry` (§B.2.1, every site), `Hooks_Equal` legacy-pair tests, F2b gettext rule (location per Q4), F2c drop. llr_16_i18n.3 amended (meta.decision). Re-measure hooks.ads (4 rows). | standard + 3 backends + prove-diff (hooks.ads/adb On) + validate-reqs | 1.5 d |
| P7e-5 | Machine r1: `Apply_Record_Failure` Pre (two conjuncts), `Record_Raised` Pre, branch `:= True`. | standard + prove-diff (machine) + coverage (machine files) | 0.5 d |
| P7e-6 | Machine r2: `Wait_Consistent` invariant (§B.3 r2), Post/Pre additions at the write sites, merged Pre_Hooks/Post_Hooks arm with `Hook_Point_Of`. | standard + prove-diff (NEW 0; any NEW unproved is a human decision) + coverage (machine) | 1.5 d |
| P7e-7 | Machine r3: spike (does gnatcov count a ghost function used only in contracts under `-gnata`?), then the chosen construct (Q2). | coverage (machine files) | 0.5 d |
| P7e-8 | Root API: remove `Get_Engine` (D-l); `Set_Mode` contract (D-j) with the rewritten contract test; branch removal. | standard + e2e + validate-reqs | 0.5 d |
| P7e-9 | Typed D-i (+ Q6): LLR amend + end-to-end test. | standard + coverage (typed) | 0.5 d |
| P7e-10 | Root D-a, D-b, D-f: exit codes and recorded order, exact tests. | standard + e2e (exit codes) | 1 d |
| P7e-11 | Root D-c, D-d, D-e (spans, condition wording), llr_15_diagnostics.7 and llr_9_val.17 amendments, exact tests, `.pot`. | standard + `.pot` + 3 backends | 1 d |
| P7e-12 | Root D-g, D-h (early-exit mask, §C.1 test plan, flip of `Test_Builtin_Version_At_Sub_Level`, llr_8_parse.41 AC14 amendment), D-g msgid, llr_1_cmd.58 status → implemented. `.pot`. | standard + `.pot` + e2e | 1.5 d |
| P7e-13 | Root D-k: new LLR, code, exact test, `.pot`. | standard + `.pot` | 0.5 d |
| P7e-14 | Root null-root / provider-null / Example_At / spellings (F5b, F5c, F5f, F5g) per P7e-0. | standard + coverage (scoped) | 1-1.5 d |
| P7e-15 | Capacity (F5d, after Q1) and the eight `when others` blocks (after the human's block decisions, §B.5). | standard + coverage (scoped) | 1-2 d |

Estimated total: 12-15 Haiku-days including gates. P7e-15 waits on Q1 and on the human's block decisions.

### Closing sequence of KI-048

1. `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` green, unrestricted, no regression (the four machine rows at 0).
2. `gmake coverage-baseline-update` in a **separate** commit (`chore(coverage): ratchet baseline after KI-048 P7e`): improvements only, no RESET, no `--allow-regressions`.
3. Close KI-048 in `docs/known-issues.md`, with the commit range.
4. Update `STATUS.md`.
5. `gmake ci-local-fast`: green.
6. Push: **ask the human** (outward-facing).

---

## F. Open questions for the human

Answered and removed from this list: the SPARK status of root_command (fact, A.5; Track 3 out of scope); the Boolean arm (answered, §0.1); `Add_Dump_Hook` Pre (decided, §0.1); the Xcov alternatives (removed: design-out only; the `when others` exemption is the only one, §B.5).

**Q1 — capacity: silent drop, Result, or Pre?** [HEAD] `Add_Argument` / `Add_Flag` / `Add_Option` (root and per-command, `root_command.adb:1653-1683`, `1843-1875`) do nothing when `Count >= 70` (`Max_Custom_Args`, `.ads:2227`). A user who registers a 71st option loses it with no diagnostic: a silent data loss in the public API, which is a defect in its own right.
- (a) Result error: the add procedure returns an error (`Aclida.Results`), a reachable branch with a test. Signature change.
- (b) Pre: a run-time contract; a 71st registration then fails with `Assertion_Error` under `-gnata` and silently drops in a release build (worst of the three).
- (c) Keep the silent drop: no change; it stays a defect.
- (d) Lift the cap (bounded storage sized from the real need).
- Framework evidence (grep only, so a weak claim): a grep of clap's `clap_builder/src/builder/arg.rs` and `command.rs` for `max`, `limit`, `too many` finds only doc comments, no argument-count cap; a grep of cobra's `*.go` and click's tree for `max_args`, `MAX_ARGS`, `maxArgs`, `too many arguments` finds none. Not an exhaustive review of the frameworks. Recommendation: (a), or (d) if the 70 cap is not a product rule. The 70 value is the human's to confirm.

**Q2 — does gnatcov count a Ghost function used only in contracts?** [HEAD] `Well_Formed` rows `.ads:241, 243` are contract-only and are evaluated at run time under `-gnata` (Pre of `Chain_Next`, `.ads:360, 391, 409`). Spike in P7e-7. Options: (a) ghost function, if gnatcov then drops it; (b) the invariant as a `Type_Invariant` so no run-time predicate exists; (c) a proved postcondition removing the two terms. Recommendation: spike first; the decision follows the result.

**Q3 — `Set_Options_Format_Config`: explicit raise or Pre?** [HEAD] The body raises `Assertion_Error` explicitly (`adb:3470`). A Pre would be suppressed under `-gnatp`; the explicit raise is not. Options: (a) keep the explicit raise (no change); (b) Pre; (c) Result. Recommendation: (a) until the Result policy of Q1 is decided, then align.

**Q4 — where does the gettext empty-translation rule live?** Candidates: `Aclida.CLI.I18n.Call_Sites.Tr_Template` (one place for every msgid) or `Default_Hook_Error_Message` (hooks only). Recommendation: `Tr_Template`, because the rule "an empty translation is not a translation" is general and llr_16_i18n.3 is general. Confirm before P7e-4.

**Q5 — msgid churn for D-b and D-i.** Do the joined D-b text and the D-i involvement text reuse existing msgids (no `.pot` change), or do they need new ones? Confirm when each lot is written.

**Q6 — the comparison condition (`typed_constraints.adb:308`).** The same absent-option guard as line 322. Options: (a) apply D-i to both (recommended: one rule, one LLR); (b) range only. Confirm before P7e-9.

**Q7 — release-build policy for public run-time contracts.** In a release build without `-gnata`, a Pre on a public Off-unit subprogram does not reject invalid input: `Set_Mode (Root, Mode_Topic)` (D-j) and `Add_Dump_Hook` (§D) would then run unchecked. Options: (a) accept: a run-time contract, documented in the public reference, with a public-path test under `-gnata`; precedent: clap runs its builder checks (`assert_app`) only under `#[cfg(debug_assertions)]` (`existing/frameworks/clap/clap_builder/src/builder/command.rs:33-34`, `debug_asserts.rs`); (b) validate at the public entry point and return an error (Result), as Q1(a) would do for capacity. Recommendation: (a) for the two decided contracts, because they are the human's choices, with the release-build behaviour written in the API doc; (b) as the rule for any future public entry point that a user can misuse. Confirm the policy before P7e-3 and P7e-8.

---

## Gates run for this study

- `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli`: run at HEAD 696d601b, red with the two machine regressions. Log `/tmp/p7e-cov.log` (not committed).
- Read and grepped in this revision: `execution_machine.ads` 100-116, 186-240, 238-280 (Well_Formed); `execution_machine.adb` 1-22, 20-110, 109-149, 140-165, 152-165, 177-206, 209-240, 256-300; `hooks.ads` 240-300; `hooks.adb` 1-200, 330-468; `root_command.adb` 1255-1290, 1645-1690, 1838-1880, 3880-3935; `aclida_level_classification_tests.adb` 95-175; `docs/proof/boundaries.md` 148-162; `docs/plans/2026-11-22-road-to-1.0.0.md` (T3 table).
- No production code, no test, no baseline changed.
