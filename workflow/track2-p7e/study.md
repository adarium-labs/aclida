# KI-048 P7e — design-out study

Status: DRAFT 1 (study only; no production code, no tests, no baseline change).
Base: `main` 696d601b. `libs/cli/src` unchanged since 3ded8c76 (verified: `git diff 3ded8c76 HEAD -- libs/cli/src` is empty), so the P7d inventory line numbers are valid at HEAD.

Evidence tags used below:
- **[HEAD]** verified in this worktree by reading the code or by the current gnatcov XML.
- **[inv]** carried from `workflow/track2-p7d/*.md` (P7d inventory, measured before L1/L2). Re-check in the lot that touches the row.
- **[PROPOSAL]** an Xcov exemption or any other choice that needs the human (SPARK rule: propose, never decide).

Method note: Serena resolves Ada symbols (`find_symbol`) but `find_referencing_symbols` returns empty for every Ada name tried (`Get_Engine`, `Set_Options_Format_Config`, `Set_Mode`). Callers below come from `ctx_search` over `libs/cli` (text match, capped at 20 hits per query; counts are a floor). Every caller-based claim must be re-checked by the sub-lot that depends on it.

---

## 0. Decisions (human), folded from the orchestrator notes

Source notes (now deleted from the tree, content kept here): `workflow/track2-p7e/p7d-decisions.md`, `workflow/track2-p7e/p7c-unreachable-candidates.md`.

### 0.1 Scope decisions

| Date | Decision | Consequence in this study |
|---|---|---|
| 2026-11-22 | root_command tests: cover Track 3 code first until clearly under baseline 430 (~5 sub-lots); the rest is debt toward 95 %. | P7d-2 sub-lots, not P7e. Root is at 406 [HEAD], under the 430 ratchet. |
| 2026-11-22 | ALL unreachable code goes to a separate production lot **P7e design-out** (Pre / not null / subtype / proved invariant). No Xcov. `prove-diff` NEW 0. Ratchet after P7d and again after P7e. | §B, §E. |
| 2026-11-22 | 26 `when others` in root_command: delete where the guarded code is SPARK On (AoRTE); in Off parts keep one re-raise wrapper at the boundary + Xcov exemption, submitted block by block. | §B.5. **Correction:** HEAD has **8** `when others` in root_command.adb (lines 3172, 4118, 5073, 6767, 8659, 8813, 8963, 9037) [HEAD]. "26" counted coverage rows, not handlers. |
| 2026-11-22 | Reachable without LLR (typed_constraints 49-51/322, exec 404, Options_Format_Config, Get_Engine, Get_Path_String, Field_Loc, Typed_Name_Of): write LLR (meta.decision) then tests. | P7d-L1 / P7d-L2 done (branch track2/p7d-llr, 696d601b). Remaining: exec 404 is still open (§B.3). |
| 2026-11-22 | `Add_Dump_Hook` gets Pre (No_Command or id ≤ Command_Count). `Is_Global_Hook_Registered`: `not null` parameter. Empty translation → gettext rule (fallback to default) applied once at the Off boundary, drop the 4 guards in hooks.adb, amend llr_16_i18n.3. Hook_Procedure is already `not null` (hooks.adb:456 C3 is redundant). typed_constraints 322: option involved in the diagnostic EVEN WHEN ABSENT (behaviour change + LLR). | §B.2, §C D-i, §D. |
| 2026-11-22 | Boolean typed positionals/options: ADD the feature (clap/click/picocli do) as a new lot placed WITH plan lot 3 (case follow-up), before KI-045. Serialization Boolean arm stays counted until then. | §B.1 row 2 (Accepted_Values arm), §F Q7. |
| 2026-11-23 | llr_20_shell.23 amended (translatable note with token + provider, not frozen phrase). llr_3_hooks.18 clarified (exit 3 only if the run is not already failed). | Done in L-lots; no P7e work. |
| 2026-11-23 | Deprecated positional warns "argument '<name>' is deprecated" like click (extend llr_15_diagnostics.12, fix msgid in P7e, test). Version request is ROOT ONLY (sub `-V` / `--version` = unknown option unless user-defined): write LLR + test, align code in P7e. `--version` output LLR → LLR lot. Dead `Character'Val(0)` help-short guard → P7e. | D-g, D-h, §B.5. |
| 2026-11-23 | Span decisions (llr_15_diagnostics.7): see §C D-c, D-d, D-e. | §C. |
| 2026-11-23 | Q1-Q5 (P7d-2g/2k/L2 questions) dispositioned: Q1 → D-j; Q2 → D-k; Q3 → D-e; Q4 → llr_1_cmd.58 status approved (not implemented) until D-h; Q5 → D-l. | §C D-e, D-h, D-j, D-k, D-l. |

### 0.2 Defect register (D-a … D-l)

Each defect is a production fix in the P7e lot; each fix ships with its exact test (the notes' rule). Line numbers are from the P7d inventory [inv] unless marked [HEAD]; all re-verified in §C.

| ID | One-line defect | Human disposition |
|---|---|---|
| D-a | Finalizer error numbered after a handler-chosen exit 4 → run exits 2. | Fix: keep handler code 4. |
| D-b | Recorded diagnostic lost when On_Post_Parse raises or rejects after a recorded binding error (also: hook rejection after a recorded failure). | Fix: write recorded text, then the rejection (`<recorded>; <rejection>`). |
| D-c | Primary span chosen by rule order, not command-line order (several forbidden / several requirers). | Amend llr_15_diagnostics.7 + fix code (sort by position). |
| D-d | Value rule + `With_Message` + missing argument: value span primary; the insertion must be primary. | Fix code. |
| D-e | Value-condition rule with no target says "the combination of … is not allowed"; must state the condition first. Bare conditional `Fail` wording (Q3) folds here. | Fix code. |
| D-f | `help <unknown>` writes the unknown-target error BEFORE an earlier-recorded hook warning. | Fix code; llr_7_exit_codes.19 requires recorded order. |
| D-g | Deprecated positional says "option". | Fix msgid → "argument" (.pot impact). |
| D-h | `--version` / `-V` answered on every command (sub-commands too), before `--`. Root only is the decided rule. | Fix code (root only). llr_1_cmd.58 stays `approved`, not `implemented`, until the fix lands. |
| D-i | typed_constraints:322: absent option must be named as "involved". | Behaviour change + LLR amendment. |
| D-j | Root may be in `Mode_Topic`; the unknown-first-word check is then silent. | Designed out: Pre on `Set_Mode` (root cannot be topic). |
| D-k | Empty first word after a command with sub-commands gets no diagnostic. | Outcome: `unknown command ''` usage error (cobra style). LLR + code + test. Dash-leading word stays an option. |
| D-l | `Get_Engine` returns the engine BY VALUE, so a handler attached to the copy never reaches the root. | Removed from the public API in P7e; drop llr_1_cmd.61 and its test. |

### 0.3 Other dispositions

- Empty word / dash-leading (Q2): D-k. Bare conditional wording (Q3): D-e.
- `llr_1_cmd.58` (version root-only): status `approved` until D-h.
- Get_Engine (Q5): removed (D-l).

---

## A. Current violation inventory (5 files, HEAD)

### A.0 Gate state

`gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` run once at HEAD 696d601b [HEAD]. The gate is **red**, with one reason only:

| File | Baseline (`tools/coverage_baseline.json`) | HEAD non-exempted violations | Gate |
|---|---|---|---|
| `aclida-cli-execution_machine.adb` | absent (0) | **2** | regression 0 → 2 |
| `aclida-cli-execution_machine.ads` | absent (0) | **2** | regression 0 → 2 |
| `aclida-cli-command-serialization.adb` | 105 | 25 | improvement (ratchet can lower) |
| `aclida-cli-commands-root_command.adb` | 430 | 406 | improvement (my XML count; the gate's own count is 403 at P7d-2g, the difference is counting, not code) |
| `aclida-cli-hooks.adb` | 13 | 11 | improvement |
| `aclida-cli-validation-typed_constraints.adb` | 24 | **0** | improvement (P7d-L1 closed rows 49-51, 322 is still open as D-i behaviour) |
| `aclida-cli-i18n-call_sites.adb` | 0 | 0 | closed |

`aclida_cli_config.ads` is measured but not in the expected inventory (gate note, not a violation).

So **check-coverage goes green** once the four execution_machine rows are designed out. The other rows are ratchet improvements, not blockers. The P7e scope is still the full set, per the decision, so that no violation is left "by debt".

Raw extraction: `/tmp/p7e/current-viol.tsv` (not committed), produced by `/tmp/p7e/viol.py` over `reports/coverage/xml`.

### A.1 aclida-cli-execution_machine.adb (2) and .ads (2): the regressions

| Row | Kind | Snippet [HEAD] | Family | Section |
|---|---|---|---|---|
| .adb 65 | DECISION FALSE never | `Status.Message_Recorded := Status.Message_Recorded or else Text_Present;` (in `Apply_Record_Failure`) | F3 unreachable | §B.3 |
| .adb 233 | STATEMENT not executed | `Emit_Hooks (Run, Point_Pre_Handler, Act);` (arm `Stage_Pre_Hooks` of `Next`) | F3 unreachable | §B.3 |
| .ads 241 | DECISION FALSE never | `F < Run.Entered` in `Well_Formed` | F3 ghost (NO LLR) | §B.3 |
| .ads 243 | DECISION FALSE never | `Run.Raised` in `Well_Formed` | F3 ghost (NO LLR) | §B.3 |

Machine unit SPARK status [HEAD]: `aclida-cli-execution_machine.ads:49` says "SPARK_Mode On throughout", body `:9` `with SPARK_Mode => On`.

### A.2 aclida-cli-command-serialization.adb (25)

Unit SPARK status [HEAD]: body `aclida-cli-command-serialization.adb:83` `with SPARK_Mode => Off`; spec `aclida-cli-command-serialization.ads:140` `pragma SPARK_Mode (Off)`. **The whole unit is Off**: GNATprove proves nothing here. The "callers PROVE" rule cannot be discharged by GNATprove in this unit (see §F Q2).

| Line | Kind | Family | Section |
|---|---|---|---|
| 184 | outcome FALSE never (`elsif Cp <= 16#10FFFF#`) | F1 To_Wide range | §B.1 r1 |
| 192 | not executed (`Put_U (16#FFFD#)`) | F1 To_Wide range | §B.1 r1 |
| 377 | outcome FALSE never (`if not Provider_Raised`) | F1 Note_Raise | §B.1 r3 |
| 525 | MC/DC (`First <= Stored_Length and then ... = '-'`) | F1 Holder_Placeholder | §B.1 r4 |
| 657 (×2) | MC/DC (`Steps <= Cmd.Max_Path_Depth`) | F1 Command_Path cap | §B.1 r5 |
| 909 | MC/DC (`Len < Reversed'Last`) | F1 Emit_Int | §B.1 r6 |
| 1017 | MC/DC (`Kind_Untyped or else Kind_Flag`) | F1 Emit_Type_Info | §B.1 r7 |
| 1031 | MC/DC (`Kind_Float and then Float_Digits > 0`) | F1 | §B.1 r8 |
| 1040 | MC/DC (`Kind_Enumeration and then Length (Values) > 0`) | F1 | §B.1 r8 |
| 1045 | outcome FALSE never (`not Is_Empty (V.Image)`) | F1 | §B.1 r9 |
| 1360 | MC/DC (`not Is_Empty (Default_Value_As_String)`) | F1 flag default | §B.1 r10 |
| 1555 | outcome TRUE never (`if Handle = null`) | F1 rule reference | §B.1 r11 |
| 1556, 1557 | not executed (the `null` arm body) | F1 rule reference | §B.1 r11 |
| 1621 | outcome FALSE never (`not Handle_Vectors.Is_Empty (Node.Args)`) | F1 Rule_Node arity | §B.1 r12 |
| 1631 | outcome FALSE never (`Value_Count >= 1`) | F1 Rule_Node arity | §B.1 r12 |
| 1634 | outcome FALSE never (`Value_Count >= 2`) | F1 Rule_Node arity | §B.1 r12 |
| 1646 | outcome FALSE never (`Value_Count >= 1`) | F1 Rule_Node arity | §B.1 r12 |
| 1665 | outcome FALSE never (`Child < Index`) | F1 children precede parent | §B.1 r13 |
| 1902 | MC/DC (`R.Id = Id and then R.Role /= No_Role`) | F1 role | §B.1 r14 |
| 2020 | MC/DC (`not Visited (Child)`, cycle guard) | F1 registry acyclic | §B.1 r15 |
| 2252 | outcome FALSE never (`P.Provider /= null`) | F1 feed provider | §B.1 r16 |
| 2265 | outcome FALSE never (`S.Provider /= null`) | F1 feed provider | §B.1 r16 |
| 2310 | outcome FALSE never (`Natural (H.Command_Id) <= Command_Count`) | F1 hook id, Add_Dump_Hook | §B.1 r17 |

Family counts: F1 = 25 (all rows of the serialization unit; the 25 are the P7c candidates, same set).

Open point inside the 25: the Boolean `Accepted_Values` arm (decision 2026-11-22, Boolean positionals) is **not** in this list (it is covered), but it stays a counted case until the Boolean lot is built (§F Q7).

### A.3 aclida-cli-hooks.adb (11)

| Line | Kind | Snippet [HEAD] | Family | Section |
|---|---|---|---|---|
| 350 | DECISION TRUE never | `and then Legacy_Post_Hook_Handle.Is_Null (E.Legacy_Post)` (three-null skip, lines 348-351) | F2 unreachable | §B.2 r1 |
| 352 | STATEMENT not executed | `goto Continue;` (three-null skip) | F2 unreachable | §B.2 r1 |
| 382 | DECISION TRUE never | `if Length (Error_Msg) = 0 then` (Lifecycle rejection) | F2 spec conflict | §B.2 r2 |
| 383 | STATEMENT not executed | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | F2 spec conflict | §B.2 r2 |
| 393 | DECISION TRUE never | `if Length (Error_Msg) = 0 then` (Lifecycle short-circuit) | F2 spec conflict | §B.2 r2 |
| 394 | STATEMENT not executed | as 383 | F2 spec conflict | §B.2 r2 |
| 407 | DECISION TRUE never | `if Length (Error_Msg) = 0 then` (Event error) | F2 spec conflict | §B.2 r2 |
| 408 | STATEMENT not executed | as 383 | F2 spec conflict | §B.2 r2 |
| 417 | DECISION TRUE never | `if Length (Error_Msg) = 0 then` (Guaranteed error) | F2 spec conflict | §B.2 r2 |
| 418 | STATEMENT not executed | as 383 | F2 spec conflict | §B.2 r2 |
| 459 | MC/DC (`and then E.Hook = Handle`) | `not Is_Null (E.Hook)` clause, redundant | F2 redundant clause | §B.2 r3 |

Line note: the P7d inventory cites 348/352/456-C3; at HEAD the same code is at 350/352/459 (the three-null test spans 348-351, the C3 clause is on 458-459). Same code, reflowed by the P7d-L1 edits.

Hooks unit SPARK status [HEAD]: `aclida-cli-hooks.ads` is `SPARK_Mode On`; the Off helpers are `Invoke_Hook_Entry` (adb 156), `Default_Hook_Error_Message` (adb 242-243), `Raised_Hook_Message` (adb 260-262).

### A.4 aclida-cli-validation-typed_constraints.adb (0)

No current non-exempted violation [HEAD]. Rows 49-51 (Present without typed value) are closed by P7d-L1 tests (`Test_Range_Rule_Presence_Sources`, `Test_Requires_Presence_Sources`). Row 322 (absent option must be involved) is **not** a coverage row any more: it is the defect **D-i** (behaviour, §C). No design-out needed.

### A.5 aclida-cli-commands-root_command.adb (406 at HEAD; families from P7d inventory)

Unit SPARK status: **no `SPARK_Mode` aspect or pragma in `aclida-cli-commands-root_command.ads` or `.adb`** [HEAD, grep]. `workflow/track2-p7d/...` and `docs/proof/boundaries.md:153` describe a `Mirror` local procedure as SPARK Off; no `SPARK_Mode` token exists in the file at HEAD. So: which parts are SPARK On is **unsettled** (§F Q1). Until it is, §B.5 is a plan, not a decision.

P7d inventory families (U counts are the P7d-1 figures [inv], before L1/L2; **re-classify at HEAD in sub-lot P7e-0**):

| Family | Lines [HEAD/inv] | U rows [inv] | Section |
|---|---|---|---|
| F5a `when others` handlers (8) | 3172, 4118, 5073, 6767, 8659, 8813, 8963, 9037 [HEAD] | counted in defect rows (26 coverage rows) | §B.5 |
| F5b Current_Root = null (null root inside Run) | 1187, 1205, 1229, 2715, 2796, 2939, 4064, 4182, 9622-9624 (inv) | 1187(1), 1203-1230 (3), 2796-2798 (3), 2939-2941 (3), 4064-4065 (2), 9622-9624 (3) | §B.4 |
| F5c provider / shortcut provider null | 2677, 2832-2834, 2891-2893, 2939 | 2 + 3 + 3 | §B.4 |
| F5d Run_Core / Run_With_Argv outcome arms (including the defect handlers 8796-8820, 8964-8966 and 9038-9040) | inv 8695-9234 | see §C D-a/D-b | §C |
| F5e capacity (Add_Argument/Flag/Option, Custom_Args, Max_Custom_Args) | 1653, 1663, 1674, 1843, 1854, 1866 (inv); 1655, 1665, 1676, 1845, 1856, 1868 [HEAD] | 6 + 6 | §B.4, §F Q3 |
| F5f ownership / registry null-or-No_Command guards | 1352, 1732, 1750, 1762, 1948, 1983, 2594, 3834 Depth, 3874, 3910, 4150, 4180, 4317, 4399, 4463, 4518, 5014, 5118, 5323, 5428, 5522, 5624, 5819, 8118, 8524(root-topic test row, D-j), 8598-8600, 9643, 9716, 9727, 9793 (inv) | total ≈ 45 | §B.4 |
| F5g spellings / option definitions | 3546, 3645 (inv) | 5 | §B.4 |
| F5h Example_At / Position (raise Program_Error after loop) | 2445 (inv); 2464 [HEAD] `raise Program_Error;` | 1 | §B.4 |
| F5i Emit_Hook_Rejection empty text | 768 (inv); 770 [HEAD] | 1 | §C D-? (SPEC CONFLICT with F2) |
| F5j Shortcut usage/failure rows | 2687, 2701, 2716, 2797, 2833, 2858-2869, 2892, 2913-2922, 2940 [HEAD] | (R, not U) | tests (P7d) |
| F5k Set_Options_Format_Config raise | 3470 [HEAD] | (R, covered by a test) | §D |
| F5l Remaining R rows (tests owed) | everywhere else | — | P7d debt, not P7e |

The inventory's split (P7d-1 numbers): U 131 of 501; R 370. At HEAD 406 rows are non-exempted: the R rows still open (P7d debt, ratchet 430 holds) plus the U rows. The exact U subset at HEAD is not measured here; **P7e-0 does it** (see §E).

---

## B. Design-out per family

Notation: "callers" = who must satisfy the contract (from `ctx_search`, to re-check with Serena when the LSP resolves references). "SPARK On/Off" = the unit's status (§A). "Proof impact" is the expected change in GNATprove VCs; for Off units there is none, only runtime checks under `-gnata` (`aclida_cli.gpr:75,78`).

### B.1 Serialization (F1, 25 rows, unit Off)

Unit Off. Preference order (the SPARK rule): type-level (not null, subtype, dropped term) first; Pre only where the type cannot carry the fact; Xcov last, at the Off boundary (the whole unit is already Off, so the Xcov exemption is "PROPOSAL" for each row that needs it).

| # | Rows | Construct | Who proves / callers | SPARK | Proof impact | Test / LLR consequence | Xcov |
|---|---|---|---|---|---|---|---|
| r1 | 184, 192 | To_Wide yields only scalars; `Cp > 16#10FFFF#` unreachable. Fix at the source: `Conversion_Boundary.To_Wide` (Off, `docs/proof/boundaries.md`) postcondition `Result'Length`/range, or a subtype `Code_Point is Wide_Wide_Character`, and drop the branch. | Off boundary; no proof. Callers: all uses of Conversion_Boundary.To_Wide. | Off | none | Tests of 184/192 disappear with the branch. No LLR. | PROPOSAL if the Post is not a type change |
| r2 | 909, 1017, 1031, 1040, 1045, 1360, 1902 (one row per arm, all in this line) | Drop the terms made impossible by the type: `Len < Reversed'Last` (size buffer by Integer digit count: `Integer'Width` ≤ 11 so `Reversed : String (1 .. 11)`); `Kind_Untyped or else Kind_Flag` (flags never reach Emit_Type_Info: `Info.Kind` subtype or separate path); float/enum length terms (`Float_Digits > 0` and `Values` non-empty are invariants of the type's construction); `V.Image` non-empty (always set from `V'Image`); flag default non-empty (flags always "true"/"false"); `R.Role /= No_Role` (Add_Builtin_Command never stores No_Role). | Type/subtype; callers: Emit_Type_Info callers and Add_Builtin_Command. | Off | none | Accepted_Values Boolean arm: stays counted (Q7). | none |
| r3 | 377 | Note_Raise `if not Provider_Raised`: Pre `not Provider_Raised` on Note_Raise; callers return early after a raise (to re-check, ctx_search `Note_Raise`). | Callers prove by control flow (Off; runtime check under -gnata). | Off | none | Test of the FALSE arm: none needed. | PROPOSAL if callers cannot be shown to return early |
| r4 | 525 | Holder_Placeholder MC/DC needs a dash-only long name. Pre `Name has a non-dash character` on the caller, or accept. | Callers: Holder_Placeholder. | Off | none | Test must pass a dash-only name through the public path (over-claim rule). | PROPOSAL |
| r5 | 657 (×2) | Command_Path step cap: `Steps <= Max_Path_Depth` is a proved invariant of the registry tree depth (`Depth ≤ Max_Path_Depth` from registration). | Invariant of the registry (Add_Builtin / Add_Command). | Off | none | Requires the depth invariant as a contract on Command.Registry: not an Off-only change. | PROPOSAL (depth cap is reachable only through a registry at max depth; decide the registry limit first) |
| r11 | 1555-1557 | Rule-reference Handle non-null: `Argument_Access` is never null in a rule (callers: rule constructors). Subtype/not-null type on the rule reference field. | Type-level; constructors of rule references. | Off | none | Removes the null arm (1556-1557 not executed). | none if the field is `not null` |
| r12 | 1621, 1631, 1634, 1646 | Rule_Node arity: a discriminated Rule_Node (variant by kind) or a Pre on the builders, so `Value_Count >= 1` / `>= 2` hold by kind. | Type-level (variant) or Pre on Rule builders. | Off | none | Test of each arity case through the public rule API (llr_9_val.3). | none if variant |
| r13 | 1665 | `Child < Index`: children precede parent by construction of the rule tree (builders append children first). Make it a Pre on the attach operation, or a proved invariant. | Builders. | Off | none | none | PROPOSAL (builder order not yet a contract) |
| r15 | 2020 | Cycle guard `not Visited (Child)`: the registry is a tree (Add_* cannot make a cycle: each command is registered with a new id under an existing parent). Prove acyclicity by construction (parent id < child id ordering) or Xcov. | Registration order. | Off | none | none | PROPOSAL (Xcov is the fallback; a parent-id ordering invariant is the design-out) |
| r16 | 2252, 2265 | `Provider /= null`: make the feed component a `not null` access set once (`Register_Builtin_Shortcut_Command`). | Type-level; constructors in Off. | Off | none | Removes FALSE arms. | none |
| r17 | 2310 | Hook Command_Id outside the registry: Pre on `Add_Dump_Hook` (`Command_Id = No_Command or else Natural (Command_Id) <= Command_Count`). **Public API change** (§D). Callers: `root_command.adb:9736` (`Ser.Add_Dump_Hook (Input, H.Hook_Point, H.Priority, H.Command_Id)`, registry-built id); tests `aclida_command_serialization_tests.adb:1167-1168` (ids No_Command and Sub_Id, both valid). | Callers prove by construction (registry id) in Off; the public caller (users) is NOT provable: the Pre is a user contract. | Off (contract runtime-checked under -gnata) | none | Test: an invalid id is a contract failure, not a diagnostic (decide: §F Q5). | none |

Rows 1-17 cover all 25 coverage rows (r2 groups 909/1017/1031/1040/1045/1360/1902; r3 377; r4 525; r5 657; r11 1555-1557; r12 1621-1646; r13 1665; r15 2020; r16 2252/2265; r17 2310; r1 184/192).

Serialization is the only unit with 25 rows of unreachable code and no proof obligation: the design-out here is type-level and the only contract is the public Add_Dump_Hook Pre.

### B.2 Hooks (F2, 11 rows, unit SPARK On with Off helpers)

| # | Rows | Construct | Callers / who proves | SPARK | Proof impact | Test / LLR | Xcov |
|---|---|---|---|---|---|---|---|
| r1 | 350, 352 (three-null skip) | `Hook_Entry` (hooks.ads, private) becomes a discriminated record: `Kind : (Named, Legacy_Pre, Legacy_Post)`, each variant carries **one** non-null handle, so an all-null entry is not representable. The skip (adb 348-353) disappears. | Constructors: the four `Register_*_In_Vector` (adb 73-132) each build exactly one variant (verified [HEAD]). No Pre needed. | On (type) | new variant VCs, low risk: discriminant checks prove by construction | Test for the skip: none (unreachable). `Insert_Hook_Entry` unchanged. | none |
| r2 | 382-383, 393-394, 407-408, 417-418 (×4 "Length = 0" + default) | Drop the four guards. The gettext rule (empty translation → default) is applied ONCE in the Off boundary `Default_Hook_Error_Message` (adb 242-254, `I18n_Calls.Tr_Template` with `Default`), so the result is non-empty. Post `Length (Result) > 0` on the Off function (runtime-checked; PROPOSAL if the human wants no contract on Off). **Spec conflict resolved** by the gettext rule. | Callers: `Rejection_Text` (adb 287-300, which keeps its own empty test at 296 — still reachable, keep). | Off boundary | none | Amend **llr_16_i18n.3** (translation empty → default text). Test: a translator returns "" → the default message (pins the rule; exact text in §C). | none |
| r3 | 459 (`not Is_Null (E.Hook)`, C3) | Drop the redundant clause: `Hook_Procedure` is `not null access` (hooks.ads:252 per P7d), so `Handle = To_Handle(Hook)` implies non-null. | — | On | none | none | none |

Note on r2: the four guards are the only place where the SPEC CONFLICT (llr_3_hooks.4 "diagnostic always printed" vs llr_16_i18n.3 "verbatim") matters. The gettext rule makes both true: an empty translation is not a translation.

### B.3 Execution machine (F3, 4 rows, unit SPARK On)

| # | Rows | Construct | Callers / who proves | Proof impact | Test / LLR | Xcov |
|---|---|---|---|---|---|---|
| r1 | .adb 65 | `Apply_Record_Failure` is reached only from `Record_Raised (Callback_Error)`, which needs no recorded error (exit 0), so after `Has_Failure` `Message_Recorded` is True and the `or else` is always True. Replace the expression by `Status.Message_Recorded := True;`, and state the precondition on `Apply_Record_Failure` (`not Has_Failure (Status)` on entry). | Callers: `Record_Raised` only [inv; re-check with ctx_search `Apply_Record_Failure`]. Proved by GNATprove (SPARK On). | new VC: the Pre at the call site; low risk | Test: none (dead arm). llr_1_cmd.32 unchanged. | none |
| r2 | .adb 233 | `Stage_Pre_Hooks` with `Wait = Ready` never occurs in `Next` (enter + emit in one step, adb 227-229). Encode it as a Post on the step that leaves `Stage_Pre_Hooks` (`Wait = Ready` is not a reachable state), then remove the arm. Proof-backed, not a comment. | `Next` (SPARK On); callers: the Off driver `Execution.Execute_Command` (boundaries.md) — the Pre would be a runtime check there. | proved Post: new VC, medium | none | none |
| r3 | .ads 241, 243 (`Well_Formed`) | `Well_Formed` is a contract-only function (ghost). Make it a **ghost function**. Open question: does gnatcov count the ghost body in the executable? If it does, the rows stay; then either an Xcov exemption (PROPOSAL, the ghost is proof-only, so it is a boundary case) or removal of the two terms by a proved postcondition. | Contracts only (Pre/Post of `Next` and the Run predicates). | none | llr: no LLR states Well_Formed (P7d note); decision: it is a ghost invariant, no LLR. | PROPOSAL if gnatcov still counts ghost code. **Spike required (§F Q4)** |

### B.4 root_command, non-handler families (F5b-F5h, unit: SPARK status unsettled §F Q1)

| Family | Construct | Callers | Notes |
|---|---|---|---|
| F5b null root inside Run | `Current_Root` is set at Run entry and read only inside Run (completion, help, dump). Make the parameter of these helpers `Root : Root_Command_Access` (not null) — the caller `Run_Core` holds a non-null root — and drop the `Current_Root = null` tests (adb 1187, 1205, 1229, 2715, 2796, 2939, 4064, 4182). | Helpers called from Run; `Run` public. | Type-level if `Root_Command_Access` non-null at call sites. Proof: Pre `Root /= null` on the helpers (SPARK On if the unit is On). |
| F5c provider null | `Current_Shortcut_Provider` set once at adb 10057 before handlers are attached: make it `not null` (set by `Register_Builtin_Shortcut_Command`), delete `No_Provider_Error` (adb 2677) and the three guards 2832-2834, 2891-2893. | `Register_Builtin_Shortcut_Command` (single writer). | Type-level. |
| F5e capacity | `Add_Argument/Flag/Option` (adb 1653-1866) check `Root.Custom_Args.Count < Max_Custom_Args`. **Not unreachable:** the public API is called by user code, so the FALSE arm IS reachable by a user registering more than the cap. A Pre would move the check to users (an unprovable contract). **Decision needed** (§F Q3): Result-based error (reachable, tested) or lift the cap. | user code. | Classified "U capacity" in P7d: this is wrong; re-classify as R-with-decision. |
| F5f registry guards | Registry/ownership guards (1352, 1732, 1750, 1762, 1948, 1983, 2594, 3834, 3874, 3910, 4150, 4180, 4317, 4399, 4463, 4518, 5014, 5118, 5323, 5428, 5522, 5624, 5819, 8118, 9643, 9716, 9727, 9793) are invariant-by-type candidates; each needs the row's own decision in P7e-0. | | |
| F5g spellings | `Spellings_Conflict` (3546), `Build_Option_Definitions` (3645) re-check: the conflict is checked at Add (callers) → Pre on Build, or proved invariant. | | |
| F5h Example_At | `raise Program_Error` after the loop (adb 2445-2464): Pre `Position <= Example_Count` on Example_At; the post-loop code is dead → remove. | Callers: the Example builders (ctx_search). | Pre is a contract on the public API ("Example_At" — check whether public; if public, PROPOSAL). |

### B.5 root_command defect handlers (`when others`, 8 sites at HEAD)

Human rule (2026-11-22): SPARK On parts → **delete** the handler (the guarded code must then be AoRTE; if it is not, the defect is in the code, not in the handler). Off parts → keep one re-raise wrapper at the boundary, with an Xcov exemption, block by block.

| Line (HEAD) | Handler | Status | Action |
|---|---|---|---|
| 3172 | `when others =>` | unknown | classify in P7e-0 |
| 4118 | `when others =>` | unknown | classify in P7e-0 |
| 5073 | `when others =>` | unknown | classify in P7e-0 |
| 6767 | `when others =>` (Write_Pending_Translator_Records path, P7d-2i U row 6768) | unknown | classify |
| 8659 | `when others =>` (defect handler, inv 8685-8686) | unknown | classify |
| 8813 | `when others =>` (defect handler, inv 8796-8820) | unknown | classify |
| 8963 | `when others =>` (defect handler, inv 8964-8966) | unknown | classify |
| 9037 | `when others =>` (defect handler, inv 9038-9040) | unknown | classify |

Blocked: the SPARK status of root_command (§F Q1). The handler rows are coverage rows of U kind; they do not disappear by themselves. Deleting a handler on an On part makes the code's exception path reachable → AoRTE must be proved, so a proof VC appears (prove-diff NEW must stay 0: any new unproved check is a human decision).

### B.6 Machine and typed (done above)

Typed: no design-out (0 rows). Machine: §B.3.

---

## C. Defects D-a … D-l

Each row: root cause (file:line, [HEAD] or [inv]), fix, LLR(s), exact test, API / .pot / golden impact. "Test" names the regression test to write; it must go through the public path the LLR names (over-claim rule from the P7d notes).

| ID | Root cause | Fix design | LLR(s) | Test that pins it | API / .pot / golden |
|---|---|---|---|---|---|
| D-a | Run_Core finalizer error numbering: the numbering after a handler-chosen exit 4 exempts translator records only (root_command.adb:8581 `Translator_Records.Contains (Reported_Number)` [HEAD]) → run exits 2. | When a handler has chosen a code, keep it: the finalizer error is numbered but does not change the code. | llr_1_cmd.22, llr_7_exit_codes.20 | `Test_Finalizer_Error_After_Handler_Exit_Keeps_Code_4` (through Root.Run; handler sets 4; finalizer raises; expect exit 4 and the finalizer text in the recorded order). | none; no msgid |
| D-b | On_Post_Parse raise after a recorded binding error: the `Post_Parse_Hook_Raised` arm calls only `Report_Raised_Hook` (adb:7970-7971 [HEAD]; enum `Run_Failure_Kind` 6777). A hook REJECTION after a recorded failure too: the pending-rejection path emits only the rejection (adb:6911-6914, 7964-7967 [HEAD]). | Emit the recorded diagnostic first, then the raise / rejection text (`<recorded>; <rejection>`). | llr_7_exit_codes.19, llr_3_hooks.14 | `Test_Post_Parse_Raise_After_Recorded_Binding_Error_Writes_Recorded` and `..._Rejection_..._Joins_Text` (exact text). | msgid: the joined form may be a new msgid: check `.pot` (regenerate) |
| D-c | Several forbidden / several requirers: primary span chosen by rule order, not command-line order (Constraint_Diagnostic 4531-4900 [inv]). | Sort the candidates by position (command-line order) before choosing the primary (first in command line); others secondary. | llr_15_diagnostics.7 (AMEND: primary on the first in command-line order; secondary on others; rule order is not the criterion). | `Test_Several_Forbidden_Primary_Is_First_In_Command_Line` (two forbidden args given in reverse rule order). | none; spans only |
| D-d | Value rule + `With_Message` + missing argument: the value span is primary; the insertion (the missing-argument span) must be primary (adb ~4786-4806 [inv]). | Swap: insertion primary, value secondary. | llr_15_diagnostics.7 | `Test_Value_Rule_With_Message_Missing_Insertion_Is_Primary`. | none |
| D-e | Value-condition rule with no forbidden / missing target: message "the combination of … is not allowed" (should state the condition first); msgid `"the combination of {0} is not allowed"` at adb:4742 [HEAD]; bare conditional `Fail` wording at adb:5051 [inv]. | Message states the condition first; when a target exists, the current forms stay. | llr_9_val.17 (wording: amend to state the condition first; LLR currently silent on wording: the decision is recorded here). | `Test_Value_Condition_Without_Target_States_Condition_First` (the msgid changes, .pot). | **.pot: new msgid(s)**; translators must retranslate |
| D-f | `help <unknown>`: the unknown-target error is written before an earlier-recorded hook warning. The unknown-target msgid `"unknown command '{0}'"` is at adb:2757 with span `Help_Word_Loc` (body at adb:4180) [HEAD]; the ordering site is in Handle_Help 2707-2740 [inv]. | Write the recorded items in recording order (warning first). | llr_7_exit_codes.19 | `Test_Help_Unknown_Target_After_Hook_Warning_Keeps_Order` (exact order). | none |
| D-g | Deprecated positional message says "option": the option text is msgid `"option {0} is deprecated"` at adb:8171 [HEAD]; the command text is at adb:8139 [HEAD]. The positional path that reuses 8171 is [inv, to verify in P7e-11]. | Message: "argument '<name>' is deprecated". | llr_15_diagnostics.12 (extend to positionals) | `Test_Deprecated_Positional_Warns_Argument` | **.pot: msgid change** (old msgid retired) |
| D-h | `--version` / `-V` answered on every command: `Should_Early_Exit` (adb:1255-1287 [HEAD]; the `--version`/`-V` loop 1279-1287 has no level check; called at adb:3926 for every command). The bundled `-V` root-only path is at adb:3889-3893 [HEAD]. Root only. | Restrict the early exit to the root command (sub-command `--version` is an unknown option unless user-defined). Framework evidence: clap's `version` is per Command and not propagated unless `propagate_version = true` (`existing/frameworks/clap/examples/tutorial_derive/03_04_subcommands.rs:5`); cobra adds the version flag only on the root (no sub-command propagation by default). Decided: root only. | llr_1_cmd.58 (status: approved until fixed) | `Test_Sub_Command_Version_Is_Unknown_Option` (sub `-V` and `--version` → unknown option). | none (behaviour) |
| D-i | `typed_constraints.adb:322` (range) `if Is_Present (Self.Option_Ref) then Cond_If.Add (...)`: an absent option is never added to the involvement list [HEAD]. The same guard is at adb:308 (comparison condition, not in the decision: Q10). | Include the absent option in the diagnostic's involved set (no span: no token). | llr_9_val.4 (and llr_15_diagnostics.7 "one span per involved argument that has a token" stays; the involvement statement is new) | `Test_Range_Rule_Absent_Option_Is_Involved` (end-to-end via Root.Run). | none; msgid may change (note: check) |
| D-j | Root in `Mode_Topic`: branch 7548 (`Mode_Allows_Check := False`), the unknown-first-word check silent at 7511/7535-7542 [HEAD]. Root-topic test (8524 inv). | Designed out: Pre on `Set_Mode`: when Root, Mode /= Mode_Topic. Callers in root_command.adb 1501, 1506 use Mode_Direct/Mode_Hybrid (proved). The branch and the root-topic test go away. | none new (decided; the Pre is a contract, state it in an LLR if the human wants one) | the root-topic test is deleted; add `Test_Root_Set_Mode_Topic_Is_Rejected` only if the human wants a contract test (Pre = runtime check under -gnata). | Public API: Set_Mode Pre (§D) |
| D-k | Empty first word after a command with sub-commands: the check at adb 7580 is `not Is_Empty (First_Arg) and then Element (First_Arg, 1) /= '-'`, so an empty word never gets the unknown-command diagnostic. | Empty word → `unknown command ''` usage error (cobra: `unknown command "x" for "root"`). Dash-leading stays an option. | new LLR or amend llr_1_cmd.* (unknown command) — to write (LLR lot, meta.decision) | `Test_Empty_First_Word_After_Sub_Commands_Is_Unknown_Command` (`app ""`). | **.pot: new msgid** |
| D-l | `Get_Engine` returns the engine by value (adb 1534-1537; spec `.ads:294`): a handler attached to the copy never reaches the root. | Remove `Get_Engine` from the public API (spec 294, body 1534-1537). | drop llr_1_cmd.61 and its test | removes `Test_Get_Engine_Holds_Attached_Handler` (`aclida_root_command_branch_tests.adb:298-310`) and the comment at `aclida_captured_run_tests.adb:4724` | **Public API removal** (§D). No caller in src; tests only. |

Notes:
- D-e wording: the human chose "state the condition first". The exact message is a translator-visible msgid; the .pot is regenerated in the same lot.
- D-g and D-e are the only msgid changes that the human has already approved. D-b/D-f/D-i msgid changes are not decided: check in each lot whether the text changes (`.pot` regenerate, translations stale: note it).

---

## D. Public API changes (P7e)

| API | Change | Reference framework practice | Decision status |
|---|---|---|---|
| `Add_Dump_Hook` (serialization.ads:587) | Pre: `Command_Id = No_Command or else Natural (Command_Id) <= Command_Count` (inv 2310) | No equivalent (dump registry is Aclida-specific). Contracts over runtime diagnostics: a Pre is the SPARK way; the explicit alternative is a `Result` (aclida's error pattern). | Decided (2026-11-22). Pre vs Result: §F Q5. |
| `Get_Engine` (root_command.ads:294) | Removed (D-l) | clap, cobra, click: no engine accessor. | Decided (2026-11-23). |
| `Set_Mode` (root_command.ads:204) | Pre: a root cannot be `Mode_Topic` (D-j). Callers in src are Mode_Direct / Mode_Hybrid. | clap: no topic mode. cobra: `help` is a command (not a mode of the root). | Decided. |
| `Set_Options_Format_Config` (root_command.ads:2052; body 3467, explicit raise 3470) | The explicit `raise Ada.Assertions.Assertion_Error` is replaced by a Pre `Is_Valid_Options_Format_Config (Config)`. **Behaviour change under `-gnatp`**: a Pre is suppressed when assertions are off, the explicit raise is not. | Reference: none for this shape. | Open: §F Q6. |
| `Is_Valid_Options_Format_Config` (3418) | Option: subtype Length 0 … 16 (removes 3423-3424; the other arms stay) | — | Open (decision for the human if the subtype is the chosen design). |
| `Root.Add_*` capacity (1653-1866) | depends on §F Q3 | — | Open. |
| `Set_Mode` / `Get_Engine` / `Add_Dump_Hook` documentation (`docs/guide`) | update in the same lot as the API change | — | — |

`.pot` impact (gettext msgids, decided and possible): D-e (new), D-g (changed), D-k (new), D-b/D-i (to check). The `.pot` is regenerated only when a msgid changes; the gate for each lot runs the `.pot` check (to be confirmed: `grep -rn pot Makefile`).

Golden impact: only D-g/D-e/D-k change rendered text; goldens in `libs/cli/tests` that pin those texts must be updated in the same lot (to be listed in P7e-0).

---

## E. Sub-lots (P7e-0 … P7e-14)

Each sub-lot is ≤ 1 day of Haiku work, one theme, independent where possible. Standard gate for every sub-lot:

1. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` (RC 0, 0 failed assertions).
2. Backends: `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` (plus `standard`). Mandatory when a string-handling unit is touched.
3. `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_FILES=<touched base names>` (scoped; must be 0 new violations on touched files).
4. `gmake prove-diff` (NEW 0; the Makefile help says `CRATE` narrows it) and, for touched SPARK On units, `gmake prove PROVE_ARGS=...` (`tools/prove.sh`; the crate-scoped argument syntax is to be checked in P7e-0). A proof-baseline change is a human decision.
5. `gmake validate-reqs` and `gmake trace-check` (RC 0).
6. For behaviour changes: `gmake e2e` (bbt).

| Sub-lot | Scope | Gate additions | Est. |
|---|---|---|---|
| P7e-0 | Re-classify every root_command non-exempted row at HEAD (U / R / DECISION), list the `when others` handlers with their SPARK status, list golden files that pin D-e/D-g/D-k texts. Doc-only (`workflow/track2-p7e/root-classification.md`). | standard gate (no code); no coverage change | 0.5 d |
| P7e-1 | Serialization type-level r1, r2, r11, r12, r16 (subtypes, not-null fields, variant Rule_Node). Off unit: no proof VC. | standard + 3 backends (string-length code) | 1 d |
| P7e-2 | Serialization Pre / Xcov items r3, r4, r5, r13, r15 — **PROPOSALS** (human decides each, §F Q2). Only the ones the human accepts. | standard + coverage scoped | 0.5-1 d |
| P7e-3 | Serialization `Add_Dump_Hook` Pre (r17) + test + doc. Public API change. | standard + e2e (dump registry) | 0.5 d |
| P7e-4 | Hooks: discriminated `Hook_Entry` (r1), drop the 4 guards (r2) with the gettext rule in the Off boundary, drop C3 (r3). LLR llr_16_i18n.3 amended (meta.decision). Test: empty translation → default. | standard + 3 backends + prove-diff (hooks.ads SPARK On) + validate-reqs | 1 d |
| P7e-5 | Execution machine: r1 (`Apply_Record_Failure`), r2 (`Next` arm + proved Post). | standard + prove (machine unit: VC count) + coverage scoped to machine files | 1 d |
| P7e-6 | Execution machine: r3 `Well_Formed` ghost. **Spike first** (does gnatcov count ghost code? §F Q4). Then the change. | coverage scoped; check-coverage must reach 0 on machine .adb/.ads | 0.5 d |
| P7e-7 | Public API removals/Pre in root: D-l (`Get_Engine`), D-j (`Set_Mode` Pre); delete the root-topic test and llr_1_cmd.61's test. | standard + e2e + validate-reqs | 0.5 d |
| P7e-8 | Typed D-i (absent option involved) + LLR amend + test. | standard + coverage typed_constraints | 0.5 d |
| P7e-9 | Root messages D-a, D-b, D-f (exit codes / recorded order): fix + exact tests. | standard + e2e (exit-code tests) | 1 d |
| P7e-10 | Root D-c, D-d, D-e (spans / condition wording): fix + LLR amend (llr_15_diagnostics.7, llr_9_val.17) + exact tests; .pot regenerate. | standard + .pot + 3 backends | 1 d |
| P7e-11 | Root D-g, D-h (deprecated positional msgid; version root-only): fix + tests; llr_1_cmd.58 status → implemented. .pot regenerate. | standard + .pot + e2e | 1 d |
| P7e-12 | Root D-k (empty first word) + LLR + test. | standard + .pot | 0.5 d |
| P7e-13 | Root null-root / provider-null designs (F5b, F5c), Example_At (F5h), spellings (F5g). Needs P7e-0 classification and the SPARK status of root_command (§F Q1). | standard + coverage scoped | 1-1.5 d |
| P7e-14 | Root `when others` handlers (§B.5) and the capacity rows (§F Q3). **Blocked** until §F Q1 and Q3 are answered. | standard + prove-diff + coverage | 1-2 d |

### Closing sequence of KI-048

1. `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` green (unrestricted; no regression; the 4 machine rows at 0).
2. `gmake coverage-baseline-update` in a **separate** commit (`chore(coverage): ratchet baseline after KI-048 P7e`), improvements only (no RESET, no `--allow-regressions`).
3. Close KI-048 in `docs/known-issues.md` (status → closed, with the commit range).
4. Update `STATUS.md`.
5. `ci-local-fast` (local CI equivalent) — green.
6. Push: **ask the human** (outward-facing).

Estimate: P7e-0 … P7e-14 ≈ 12-14 Haiku-days including gates; blocked items (P7e-13, P7e-14) depend on §F answers.

---

## F. Open questions for the human

**Q1 — SPARK status of `Aclida.CLI.Commands.Root_Command`.** [HEAD] No `SPARK_Mode` in `.ads`/`.adb`; the body uses `SPARK.Containers.Formal` (`.ads:83-84`), and `docs/proof/boundaries.md:153` says a local `Mirror` is Off (no such pragma at HEAD).
- Options: (a) the unit is SPARK On by default and the Off parts must be added explicitly; (b) the unit is Off as a whole (then all root rows are Xcov at one boundary: bad, large); (c) split the unit.
- Recommendation: (a), settle it in P7e-0 with `gnatprove -P` on the unit and record in `boundaries.md`. This decides §B.5 and F5b/F5c.

**Q2 — serialization is entirely SPARK Off; "callers prove" cannot be discharged by GNATprove.** [HEAD] `command-serialization.adb:83`, `.ads:140`.
- Options: (a) type-level design-out only (§B.1 r1, r2, r11, r12, r16) and mark r3, r4, r5, r13, r15 as PROPOSAL Xcov or Pre runtime-checked; (b) move the unit to SPARK On (much larger, not in this lot).
- Recommendation: (a). The Pre items stay PROPOSAL until the human decides each (§E P7e-2).

**Q3 — capacity rows (F5e) are reachable through the public API.** [HEAD] `Add_Argument/Flag/Option` check `Max_Custom_Args`. A user can exceed it, so the FALSE arm is not a dead branch. The P7d classification "U capacity" is wrong.
- Options: (a) return a Result error (reachable; a test per arm); (b) lift the cap: unbounded storage (SPARK formal container with a bound would still need a cap); (c) keep a Pre (moves the failure to users, not provable).
- Reference practice: clap and cobra do not cap the number of arguments. Recommendation: (a) — it matches Aclida's Result pattern and the AoRTE rule, and it is reachable so it gets tested.

**Q4 — does gnatcov count ghost code?** [HEAD] `Well_Formed` (`execution_machine.ads:241, 243`) is contract-only.
- Options: (a) ghost function, check the report (spike); (b) Xcov at the ghost boundary (PROPOSAL); (c) drop the two terms by a proved postcondition.
- Recommendation: spike (P7e-6 first half); decide after the spike. No LLR either way.

**Q5 — `Add_Dump_Hook`: Pre or Result?** The decision says Pre. The public caller is a user (the id comes from the user's registry handle).
- Options: (a) Pre (contract; runtime check under -gnata; not a diagnostic); (b) Result (`Aclida.Results`, reachable, tested).
- Recommendation: (b) if the id can come from user code (it can: `Add_Dump_Hook` is public), (a) only if the human confirms users never call it. The decision text says Pre: flag for confirmation.

**Q6 — `Set_Options_Format_Config` explicit raise vs Pre.** [HEAD] body raises `Assertion_Error` at adb 3470 explicitly. A Pre is suppressed under `-gnatp`, the explicit raise is not.
- Options: (a) keep the explicit raise (current behaviour, no contract); (b) Pre (behaviour changes under `-gnatp`); (c) Result.
- Recommendation: (a) now; revisit when Result API is decided (P7e-13).

**Q7 — Boolean positional lot.** The Boolean `Accepted_Values` arm stays counted until the Boolean feature is built (decision 2026-11-22). Confirm the lot number and the placement "with plan lot 3, before KI-045": the arm is not designed out in P7e.

**Q8 — gettext empty rule location.** The decision says "applied once at the Off boundary". Candidate points: `Aclida.CLI.I18n.Call_Sites.Tr_Template` (one place for all messages) or `Default_Hook_Error_Message` (hooks only). Recommendation: `Tr_Template`, since the rule "an empty translation is not a translation" applies to all msgids, and llr_16_i18n.3 is a general rule. Confirm before P7e-4.

**Q9 — D-b/D-i msgid changes.** Those fixes may change rendered text. Confirm that the new text does not need a new msgid (default text reused) or accept the `.pot` churn.

---

**Q10 — the same absent-option guard in the comparison condition.** [HEAD] `typed_constraints.adb:308` (`Typed_Comparison_Condition.Collect_Involved`) has the same `if Is_Present (Self.Option_Ref) then Cond_If.Add` as the range condition at 322. The decision names only 322 ("option involved even when absent"). Options: (a) apply D-i to both (recommended: one rule, one LLR); (b) range only, comparison keeps its behaviour and gets its own LLR. Confirm before P7e-8.

## Gates run for this study

- `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` and `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli`: run once at HEAD 696d601b, red with two regressions (execution_machine .adb/.ads 0 → 2). Log `/tmp/p7e-cov.log` (not committed).
- No production code, no test, no baseline changed.

## Gaps in this draft (to close in draft 2)

1. §A.5 root_command rows are family-level; the per-row list (406) is in `/tmp/p7e/current-viol.tsv` and must be classified at HEAD (P7e-0).
2. The defect line numbers (§C) are from the P7d inventory, except where marked [HEAD]; each must be re-read in its sub-lot.
3. Caller claims use `ctx_search` (text match, capped); Serena returns no references for Ada names (§method note). Re-check with the LSP when it works, or with a grep per name in the sub-lot.
4. Golden files pinning D-e / D-g / D-k texts: not listed yet (P7e-0).
