# KI-048 P7e-0: classification of the root_command coverage rows at HEAD

Revision 2 (after the Terra r1 review: the 27 DECISION rows are now resolved by reading the code and the callers at HEAD). Doc only: no production code, no test, no baseline changed. Row 5118 was reclassified R -> U after the Terra r2 review (dead term; section 3).

Input: the non-exempted violations of `libs/cli/src/aclida-cli-commands-root_command.adb` in `reports/coverage/xml` (gnatcov, stmt + MC/DC), measured at HEAD of `track2/p7e` (base `68f0fbf8`; study `workflow/track2-p7e/study.md`, accepted 2026-11-24).
Extraction: `vreport.gnatcov.collect_coverage` (the parser `tools/check_coverage.py` uses); script kept under `/tmp/p7e0/`, not committed. Line numbers are HEAD lines. `[inv]` in the study = P7d numbers, see section 6.

## 0. Commands run and results

| Step | Command | RC | Result |
|---|---|---|---|
| all-coverage | `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 0 | XML written to `reports/coverage/xml`. Build 214 s. |
| check-coverage | `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 2 | Red, and only on the expected rows: `aclida-cli-execution_machine.adb` 0 -> 2 and `aclida-cli-execution_machine.ads` 0 -> 2 (ratchet regression). No other file in the gate output. |
| standard tests | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 0 | 2812 run, 2812 successful, 0 failed assertions, 0 unexpected errors. |

Count: the XML holds **406** violations for root_command; **2** are exempted (lines 4064 and 4065, the existing Xcov block at 4057-4067). That leaves **404 non-exempted rows** (the brief expected about 403). All 404 are classified below.

## 1. Summary

Counts by class, family and sub-lot. They are computed from the row table of section 2 (same data).

| Class | Family | Sub-lot | Rows |
|---|---|---|---|
| U | F5a | P7e-15b | 26 |
| U | F5b | P7e-14 | 30 |
| U | F5c | P7e-14 | 7 |
| U | F5d | P7e-15a | 12 |
| U | F5e | P7e-12 | 2 |
| U | F5e | P7e-14 | 30 |
| U | F5f | P7e-14 | 1 |
| U | F5g | P7e-14 | 9 |
| R | D-a | P7e-10 (D-a) | 1 |
| R | D-b | P7e-10 (D-b) | 2 |
| R | D-c | P7e-11 (D-c) | 3 |
| R | D-e | P7e-11 (D-e) | 4 |
| R | D-g | P7e-12 (D-g) | 1 |
| R | D-h | P7e-12 (D-h) | 20 |
| R | D-k | P7e-13 (D-k) | 1 |
| R | F5h | P7e-4b (Q4 rule) | 1 |
| R | F5j | P7d | 252 |
| R | Q7 | P7e-8 | 2 |
| **U total** | | | **117** |
| **R total** | | | **287** |
| **DECISION** | | | **0** (the 27 revision-1 DECISION rows are resolved, section 3) |
| **All** | | | **404** (= 406 XML violations minus 2 exempted) |

U families: F5a = `when others` / exception bodies and the two text helpers they alone call; F5b = Current_Root and Running_Builtins null guards; F5c = Current_Shortcut_Provider null guards; F5d = capacity guards (silent drop when contracts are off); F5e = other unreachable guards and dead terms; F5f = Example_At post-loop raise; F5g = spelling and shape conflict re-check. R families: F5j = P7d debt (reachable, test owed); D-x = reachable, closed by the defect lot; Q7 = Q7 Result lot; F5h = empty hook text.

## 2. Row by row (HEAD lines)

Class: U = unreachable through the public API (reason in the row); R = reachable, test owed (public path in the row). Sub-lot from study section E.

| Line | Genre | Extract (HEAD) | Class | Family | Sub-lot | Justification |
|---|---|---|---|---|---|---|
| 126 | STATEMENT, not executed | `Raw     : constant String := Ada.Exceptions.Exception_Messa...` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 127 | STATEMENT, not executed | `Decoded : constant String_Types.UTF_8_Decode_Result := Stri...` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 129 | STATEMENT, not executed | `if String_Types.Is_Ok (Decoded)` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 130 | STATEMENT, not executed | `return String_Types.Get_Value (Decoded);` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 132 | STATEMENT, not executed | `return To_String_Type (Raw);` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 146 | STATEMENT, not executed | `Name : constant String := Ada.Exceptions.Exception_Name (Oc...` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 147 | STATEMENT, not executed | `Text : constant String_Type := Message_Of (Occurrence);` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 149 | STATEMENT, not executed | `if Length (Text) = 0` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 150 | STATEMENT, not executed | `return To_String_Type (Name);` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 152 | STATEMENT, not executed | `return To_String_Type (Name) & String'(": ") & Text;` | U | F5a | P7e-15b | Message_Of / Exception_Identity_Text: only callers are 8685 (handler 8681) and 8811 (handler 8802); dead with the handlers (read 120-153, grep callers). |
| 230 | DECISION, TRUE never | `Length (Message) = 0` | R | F5j | P7d | R: translator failure with empty message (llr_7_exit_codes.20). |
| 242 | CONDITION, no independent influence | `Number > 0` | R | F5j | P7d | R: two failures, lower number decides (llr_7_exit_codes.20). |
| 270 | CONDITION, no independent influence | `and then (Lowest = 0 or else Diag.Sequence (D) < Lowest)` | R | F5j | P7d | R: lowest error number (llr_15_diagnostics.11). |
| 288 | DECISION, FALSE never | `Translator_Records.Contains (Number) and then (Lowest = 0 o...` | R | F5j | P7d | R: translator record vs other report (llr_7_exit_codes.20). |
| 374 | DECISION, TRUE never | `Length (Exception_Message) = 0` | R | F5j | P7d | R: validator raised with empty or non-empty message (llr_9_val.33). |
| 381 | STATEMENT, not executed | `To_String_Type ("the validator raised the exception '") & E...` | R | F5j | P7d | R: validator raised with empty or non-empty message (llr_9_val.33). |
| 499 | CONDITION, no independent influence | `Input_Length = 0` | R | F5j | P7d | R: Bind_Shortcuts empty argv, first token `--`, failed lookup (llr_20_shell.55-.58). |
| 506 | DECISION, TRUE never | `First_Token = To_String_Type ("--")` | R | F5j | P7d | R: Bind_Shortcuts empty argv, first token `--`, failed lookup (llr_20_shell.55-.58). |
| 507 | STATEMENT, not executed | `return Clone_Argv;` | R | F5j | P7d | R: Bind_Shortcuts empty argv, first token `--`, failed lookup (llr_20_shell.55-.58). |
| 548 | DECISION, TRUE never | `CO.Is_Ok (Outcome)` | R | F5j | P7d | R: Bind_Shortcuts empty argv, first token `--`, failed lookup (llr_20_shell.55-.58). |
| 549 | STATEMENT, not executed | `return Clone_Argv;` | R | F5j | P7d | R: Bind_Shortcuts empty argv, first token `--`, failed lookup (llr_20_shell.55-.58). |
| 669 | CONDITION, no independent influence | `Value_Loc.Arg = 0` | R | F5j | P7d | R: value from env or default (P7d-2a). |
| 723 | STATEMENT, not executed | `return Usage_Code (Root, Id);` | U | F5e | P7e-14 | Failure_Exit_Code: the fallback after the loop is unreachable: its 3 callers hold an error. 740 (loop found an Error, 737-740); 7965 (guard `Diag.Has_Errors` at 7962); 8483 (guard `Diag.Has_Errors` at 8459). Mechanism: internal Pre Diag.Has_Errors (Diags) (Off unit, internal Pre allowed). |
| 737 | DECISION, FALSE never | `Diag."=" (Diag.Severity (Diag.Element (Earlier, K)), Diag.E...` | R | F5j | P7d | R: warning before error (llr_7_exit_codes.20). |
| 738 | DECISION, TRUE never | `Diag.Has_Explicit_Exit_Code (Diag.Element (Earlier, K))` | R | F5j | P7d | R: warning before error (llr_7_exit_codes.20). |
| 739 | STATEMENT, not executed | `Emit_Diagnostics (Earlier);` | R | F5j | P7d | R: warning before error (llr_7_exit_codes.20). |
| 740 | STATEMENT, not executed | `return Failure_Exit_Code (Root, Id, Earlier);` | R | F5j | P7d | R: warning before error (llr_7_exit_codes.20). |
| 770 | DECISION, FALSE never | `Length (Error_Msg) > 0` | R | F5h | P7e-4b (Q4 rule) | Public path: a translator returning "" for msgid "a hook stopped the run at {0}" reaches Emit_Hook_Rejection through the default of hooks.adb:381-383 (a hook Error without message). Consult returns the translator result unchecked (aclida-cli-i18n-call_sites.adb:63-80, 115-146; aclida-cli-i18n.adb:83-90). The review reasoning (channel guarantee) covers the default only, not an empty translation. P7e-4b (empty translation -> default) makes the guard dead afterwards. |
| 832 | DECISION, FALSE never | `Index = 0` | R | F5j | P7d | R: same category set twice (llr_12_help.11). |
| 837 | STATEMENT, not executed | `Category_Priority_Vectors.Element (Priorities, Category_Pri...` | R | F5j | P7d | R: same category set twice (llr_12_help.11). |
| 839 | STATEMENT, not executed | `Updated.Priority := Priority;` | R | F5j | P7d | R: same category set twice (llr_12_help.11). |
| 841 | STATEMENT, not executed | `(Priorities, Category_Priority_Vectors.Extended_Index (Inde...` | R | F5j | P7d | R: same category set twice (llr_12_help.11). |
| 920 | DECISION, FALSE never | `Length (Name) > 2 and then not (for some K in 1 .. Count =>...` | R | F5j | P7d | R: hidden / inherited / duplicate option names (llr_9_val.5, llr_8_parse.14). |
| 920 | DECISION, TRUE never | `String_Types."=" (Result (K), Name)` | R | F5j | P7d | R: hidden / inherited / duplicate option names (llr_9_val.5, llr_8_parse.14). |
| 930 | CONDITION, no independent influence | `Args.Is_Hidden (Reg_Arg)` | R | F5j | P7d | R: hidden / inherited / duplicate option names (llr_9_val.5, llr_8_parse.14). |
| 933 | CONDITION, no independent influence | `and then (Depth = Level or else Args.Is_Inheritable (Reg_Arg))` | R | F5j | P7d | R: hidden / inherited / duplicate option names (llr_9_val.5, llr_8_parse.14). |
| 933 | CONDITION, no independent influence | `and then (Depth = Level or else Args.Is_Inheritable (Reg_Arg))` | R | F5j | P7d | R: hidden / inherited / duplicate option names (llr_9_val.5, llr_8_parse.14). |
| 1007 | STATEMENT, not executed | `Default => To_String_Type ("similar options exist: ") & Joi...` | R | F5j | P7d | R: several suggestion candidates (llr_15_diagnostics.8). |
| 1025 | STATEMENT, not executed | `Default => To_String_Type ("similar values exist: ") & Join...` | R | F5j | P7d | R: several suggestion candidates (llr_15_diagnostics.8). |
| 1101 | CONDITION, no independent influence | `and then Args.Is_Argument (Root_Cmd.Custom_Args.Args (I).Arg)` | R | F5j | P7d | R: owner match on an option, not positional (llr_12_help.30). |
| 1150 | STATEMENT, not executed | `Hide_Default_Value => True);` | R | F5j | P7d | R: help / version fallback when the user owns the spelling (llr_1_cmd.15). |
| 1163 | STATEMENT, not executed | `Inheritable        => False);` | R | F5j | P7d | R: help / version fallback when the user owns the spelling (llr_1_cmd.15). |
| 1187 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 1205 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 1206 | STATEMENT, not executed | `return null;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 1229 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 1230 | STATEMENT, not executed | `return null;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 1241 | DECISION, FALSE never | `Seen = Index` | R | F5j | P7d | R: Lookup_Positional seen index and variadic last (llr_20_shell.25/.28). |
| 1248 | DECISION, TRUE never | `Last /= null and then Args.Is_Variadic (Last)` | R | F5j | P7d | R: Lookup_Positional seen index and variadic last (llr_20_shell.25/.28). |
| 1272 | CONDITION, no independent influence | `or else String_Types."=" (Arguments (Arguments'First), To_S...` | R | F5j | P7d | R: first token `__dump-registry` (REQ-IRJSON-008); needs that argv. |
| 1272 | CONDITION, no independent influence | `or else String_Types."=" (Arguments (Arguments'First), To_S...` | R | F5j | P7d | R: first token `__dump-registry` (REQ-IRJSON-008); needs that argv. |
| 1336 | STATEMENT, not executed | `if Args.Is_Set (Argument_Ref)` | R | F5j | P7d | R: unset argument in a rule (llr_9_val.3/.4). |
| 1337 | STATEMENT, not executed | `return Args.Get_Value (Argument_Ref);` | R | F5j | P7d | R: unset argument in a rule (llr_9_val.3/.4). |
| 1339 | STATEMENT, not executed | `return Empty_String;` | R | F5j | P7d | R: unset argument in a rule (llr_9_val.3/.4). |
| 1377 | CONDITION, no independent influence | `and then Is_Ancestor (Cmd.Command_Id (Owner), Command_Id)` | R | F5j | P7d | R: inheritable short flag of a strict ancestor; P7d listed U, reachable at HEAD. |
| 1377 | CONDITION, no independent influence | `and then Is_Ancestor (Cmd.Command_Id (Owner), Command_Id)` | R | F5j | P7d | R: inheritable short flag of a strict ancestor; P7d listed U, reachable at HEAD. |
| 1655 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1665 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1676 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1736 | CONDITION, no independent influence | `Is_Registered_Command (Root, Current)` | U | F5e | P7e-14 | Is_Strict_Ancestor: every parent link names a registered command: Add_Subcommand Pre Parent <= Count and Post Child = Count (aclida-cli-command.ads:578-587); Is_Registered_Command = Id <= Count (root_command.adb:1725-1726); the count only grows. The descendant is registered at each caller (1754, 1997). Mechanism: drop the parent-side test (or Pre on the descendant). |
| 1756 | CONDITION, no independent influence | `(Root, Get_Env_Entity_Owner (Root, Index), Is_Env_Entity_In...` | R | F5j | P7d | R: env entity owner and inheritance (FUNC-ENV-014). |
| 1770 | DECISION, TRUE never | `Is_Registered_Command (Root, Command_Id)` | R | F5j | P7d | R: public Has_Conflicting_Environment_Variable with an unregistered id returns False (ads:821 documents it): public-path test. |
| 1771 | STATEMENT, not executed | `return False;` | R | F5j | P7d | R: public Has_Conflicting_Environment_Variable with an unregistered id returns False (ads:821 documents it): public-path test. |
| 1845 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1856 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1868 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | Add_* body guard `Count < Max_Custom_Args`: public Pre Has_Declaration_Capacity (User_Count < 64, ads:645-657) holds, builtins fit in BUILTIN_DECLARATIONS (6): Count < 70 before the increment; the FALSE arm is dead under -gnata (Q1, read 1653-1657). |
| 1955 | CONDITION, no independent influence | `Owner /= Cmd.No_Command` | U | F5e | P7e-14 | Is_Visible_Argument: every Custom_Args owner is the root (Root_Id, 1659, 1669, 1680) or a registered command (1849, 1860, 1872, 3081, 9165, 9185, 9207, 10075, 10090); Command_Id is 1..Max (command.ads:113), so the owner is never No_Command. Mechanism: drop the test (or narrow Custom_Arg_Entry.Command_Id). |
| 1986 | CONDITION, no independent influence | `H /= null` | U | F5e | P7e-14 | Any_Unreachable: handle vectors receive only non-null handles. Condition_Interface appends only under `Arg /= null` (aclida-cli-validation-condition_interface.adb:103-104); the other appends take Argument_Access, which is not null (aclida-cli-arguments.ads:158; concrete_effects.ads:49; constrained-strings.ads:1293). `H /= null` is always TRUE. |
| 2362 | DECISION, TRUE never | `Status = Cmd.Declared` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2363 | STATEMENT, not executed | `Cmd.Update_Command (Root.Registry, Root.Root_Id, Root_Cmd);` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2374 | STATEMENT, not executed | `Target_Cmd : Cmd.Command := Cmd.Get_Command (Root.Registry,...` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2376 | STATEMENT, not executed | `Cmd.Add_Exit_Code (Target_Cmd, Code, Description, Status);` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2377 | STATEMENT, not executed | `if Status = Cmd.Declared` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2378 | STATEMENT, not executed | `Cmd.Update_Command (Root.Registry, Id, Target_Cmd);` | R | F5j | P7d | R: Add_Exit_Code, status Declared or not (llr_7_exit_codes.1). |
| 2464 | STATEMENT, not executed | `raise Program_Error;` | U | F5f | P7e-14 | Example_At: `raise Program_Error` after the loop, under Pre Position <= Example_Count (ads:1643-1646, kept, Q11); the loop returns the entry (read 2452-2465). |
| 2514 | STATEMENT, not executed | `Root.Info_Docs.Man_Title := Title;` | R | F5j | P7d | R: Set_Man_Title / Set_Man_Source (llr_14_doc_facts.2). |
| 2519 | STATEMENT, not executed | `Root.Info_Docs.Man_Source := Source;` | R | F5j | P7d | R: Set_Man_Title / Set_Man_Source (llr_14_doc_facts.2). |
| 2607 | CONDITION, no independent influence | `Help_Index > Par.Option_Length (The_Command.Options)` | U | F5e | P7e-14 | Help_Def_Index is written only at 2614, right after the Option append; options are never removed, so the stored index never exceeds Option_Length (read 2600-2614). |
| 2674 | STATEMENT, not executed | `Default => To_String_Type ("no root command is set"))));` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2683 | STATEMENT, not executed | `Default => To_String_Type ("no shortcut provider is registe...` | U | F5c | P7e-14 | text of No_Provider_Error (2677), dead with the guards (F5c). |
| 2687 | STATEMENT, not executed | `D : Diag.Diagnostic := Diag.Error ("missing-argument", Mess...` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2695 | STATEMENT, not executed | `Default => To_String_Type ("use the form '" & Form & "'")));` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2696 | STATEMENT, not executed | `return D;` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2701 | STATEMENT, not executed | `D : Diag.Diagnostic := Diag.Error ("shortcut-error", Message);` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2703 | STATEMENT, not executed | `Diag.Add_Note (D, Reason);` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2704 | STATEMENT, not executed | `return D;` | R | F5j | P7d | R: shortcut usage / provider failure diagnostics (llr_20_shell.22). |
| 2710 | DECISION, FALSE never | `Running_Builtins.Help_Command_Path_Arg /= null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2715 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2716 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2717 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2740 | DECISION, FALSE never | `Length (Arg_Value) > 0` | R | F5j | P7d | R: `app help ""` empty word (llr_8_parse.52). D-k is the command-level twin (7580). |
| 2796 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2797 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2798 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2805 | DECISION, FALSE never | `String_Types.Length (Ver) > 0` | R | F5j | P7d | R: Handle_Version with no version set (llr_1_cmd.14). |
| 2816 | STATEMENT, not executed | `Default => App_Name & To_String_Type (" (no version set)"))));` | R | F5j | P7d | R: Handle_Version with no version set (llr_1_cmd.14). |
| 2822 | STATEMENT, not executed | `package Shr renames Aclida.CLI.Shortcuts;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2826 | STATEMENT, not executed | `else Args.String_Type_Vectors.Empty_Vector);` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2827 | STATEMENT, not executed | `Count  : constant Natural := Natural (Args.String_Type_Vect...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2832 | STATEMENT, not executed | `if Current_Shortcut_Provider = null` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2833 | STATEMENT, not executed | `Builtin_Failure (Context, No_Provider_Error);` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2834 | STATEMENT, not executed | `return;` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2836 | STATEMENT, not executed | `if Count < 2` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2845 | STATEMENT, not executed | `"shortcut add <token> <expansion...>"));` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2846 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2850 | STATEMENT, not executed | `Args.String_Type_Vectors.Element (Values, Args.String_Type_...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2851 | STATEMENT, not executed | `Exp : Shr.Token_Vector := Shr.Empty_Tokens;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2852 | STATEMENT, not executed | `R   : Shr.Result_Type;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2854 | STATEMENT, not executed | `for I in 2 .. Count` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2855 | STATEMENT, not executed | `Shr.Append (Exp, Args.String_Type_Vectors.Element (Values, ...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2857 | STATEMENT, not executed | `Current_Shortcut_Provider.all.Add (Tok, Exp, R);` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2858 | STATEMENT, not executed | `if Shr.Is_Failure (R)` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2869 | STATEMENT, not executed | `Aclida.Errors.Get_Message (Shr.Get_Error (R))));` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2878 | STATEMENT, not executed | `Default => To_String_Type ("Shortcut '") & Tok & To_String_...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2884 | STATEMENT, not executed | `package Shr renames Aclida.CLI.Shortcuts;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2888 | STATEMENT, not executed | `else Args.String_Type_Vectors.Empty_Vector);` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2889 | STATEMENT, not executed | `Count  : constant Natural := Natural (Args.String_Type_Vect...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2891 | STATEMENT, not executed | `if Current_Shortcut_Provider = null` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2892 | STATEMENT, not executed | `Builtin_Failure (Context, No_Provider_Error);` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2893 | STATEMENT, not executed | `return;` | U | F5c | P7e-14 | Current_Shortcut_Provider has one assignment (10057, Register_Builtin_Shortcut_Command) before the shortcut handlers are attached: null arm and No_Provider_Error dead. |
| 2895 | STATEMENT, not executed | `if Count = 0` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2904 | STATEMENT, not executed | `"shortcut remove <token>"));` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2905 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2909 | STATEMENT, not executed | `Args.String_Type_Vectors.Element (Values, Args.String_Type_...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2910 | STATEMENT, not executed | `R   : Shr.Result_Type;` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2912 | STATEMENT, not executed | `Current_Shortcut_Provider.all.Remove (Tok, R);` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2913 | STATEMENT, not executed | `if Shr.Is_Failure (R)` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2922 | STATEMENT, not executed | `Aclida.Errors.Get_Message (Shr.Get_Error (R))));` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2931 | STATEMENT, not executed | `Default => To_String_Type ("Shortcut '") & Tok & To_String_...` | R | F5j | P7d | R: shortcut add / remove provider paths (llr_20_shell.22/.19). |
| 2937 | STATEMENT, not executed | `package Shr renames Aclida.CLI.Shortcuts;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2939 | STATEMENT, not executed | `if Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2940 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2941 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 2945 | STATEMENT, not executed | `Prov_Count : constant Natural := Natural (Shortcut_Provider...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2951 | STATEMENT, not executed | `end record;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2953 | STATEMENT, not executed | `Max_Rows  : constant Positive := 1024;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2954 | STATEMENT, not executed | `Rows      : array (1 .. Max_Rows) of List_Row;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2955 | STATEMENT, not executed | `Row_Count : Natural := 0;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2957 | STATEMENT, not executed | `Show_Suffix : constant Boolean := Prov_Count > 1;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2959 | STATEMENT, not executed | `for P in 1 .. Prov_Count` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2962 | STATEMENT, not executed | `Shortcut_Provider_Vectors.Element (Current_Root.Shortcut_Pr...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2963 | STATEMENT, not executed | `E           : Shr.Entries := Shr.Empty_Entries;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2964 | STATEMENT, not executed | `Pn          : String_Type := Empty_String;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2965 | STATEMENT, not executed | `Raised      : Boolean := False;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2966 | STATEMENT, not executed | `Exc_Name    : String_Type := Empty_String;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2967 | STATEMENT, not executed | `Exc_Message : String_Type := Empty_String;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2971 | STATEMENT, not executed | `SPC.Try_List (H.Ptr, E, Raised, Exc_Name, Exc_Message);` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2972 | STATEMENT, not executed | `if Raised` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2974 | STATEMENT, not executed | `(Context, Shortcut_Provider_Raised_Message (Exc_Name, Exc_M...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2975 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2977 | STATEMENT, not executed | `SPC.Try_Name (H.Ptr, Pn, Raised, Exc_Name, Exc_Message);` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2978 | STATEMENT, not executed | `if Raised` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2980 | STATEMENT, not executed | `(Context, Shortcut_Provider_Raised_Message (Exc_Name, Exc_M...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2981 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2983 | STATEMENT, not executed | `for I in 1 .. Shr.Length (E)` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2984 | STATEMENT, not executed | `exit when Row_Count >= Max_Rows;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2985 | STATEMENT, not executed | `Row_Count := Row_Count + 1;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2987 | STATEMENT, not executed | `(Row_Token => Shr.Token (E, I), Row_Expansion => Shr.Expans...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2993 | STATEMENT, not executed | `for I in 2 .. Row_Count` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2995 | STATEMENT, not executed | `Key : constant List_Row := Rows (I);` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2996 | STATEMENT, not executed | `J   : Integer := I - 1;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2998 | STATEMENT, not executed | `while J >= 1 and then Rows (J).Row_Token > Key.Row_Token` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 2999 | STATEMENT, not executed | `Rows (J + 1) := Rows (J);` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3000 | STATEMENT, not executed | `J := J - 1;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3002 | STATEMENT, not executed | `Rows (J + 1) := Key;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3006 | STATEMENT, not executed | `for I in 1 .. Row_Count` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3008 | STATEMENT, not executed | `Line : String_Type := Rows (I).Row_Token & To_String_Type (...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3009 | STATEMENT, not executed | `Exp  : constant Shr.Token_Vector := Rows (I).Row_Expansion;` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3011 | STATEMENT, not executed | `for M in 1 .. Shr.Length (Exp)` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3012 | STATEMENT, not executed | `if M > 1` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3013 | STATEMENT, not executed | `Line := Line & To_String_Type (" ");` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3015 | STATEMENT, not executed | `Line := Line & Shr.Element (Exp, M);` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3017 | STATEMENT, not executed | `if Show_Suffix` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3027 | STATEMENT, not executed | `Default => To_String_Type ("(from ") & Rows (I).Row_Provide...` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3029 | STATEMENT, not executed | `Term.Emit_Line (Active_Stdout.all, Term.Plain (Line));` | R | F5j | P7d | R: Handle_Shortcut_List (llr_20_shell.22/.57). |
| 3078 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |
| 3354 | STATEMENT, not executed | `return Last_Match;` | U | F5e | P7e-14 | Custom_Arg_Slot: Pre Index <= Get_Custom_Arg_Count and the loop returns at Count = Index; the post-loop return is unreachable (read 3332-3355). |
| 3469 | DECISION, TRUE never | `Is_Valid_Options_Format_Config (Config)` | R | Q7 | P7e-8 | R: invalid Options_Format_Config: Q7 turns it into a Result (P7e-8). Not executed at HEAD (study F5i says covered: écart). |
| 3470 | STATEMENT, not executed | `raise Ada.Assertions.Assertion_Error with "invalid Options_...` | R | Q7 | P7e-8 | R: invalid Options_Format_Config: Q7 turns it into a Result (P7e-8). Not executed at HEAD (study F5i says covered: écart). |
| 3556 | DECISION, TRUE never | `or else (not Args.Is_Flag (A) and then Option_Max_Values (A...` | U | F5g | P7e-14 | Build_Option_Definitions spelling check: Has_Conflicting_Declaration (3564-3587) rejects every same-command pair that Spellings_Conflict could flag; the Add_* Pre (ads 716-796) use it: Conflict is always empty (read 3546-3557, 3665-3688). |
| 3671 | DECISION, TRUE never | `Length (Conflict) > 0` | U | F5g | P7e-14 | Build_Option_Definitions spelling check: Has_Conflicting_Declaration (3564-3587) rejects every same-command pair that Spellings_Conflict could flag; the Add_* Pre (ads 716-796) use it: Conflict is always empty (read 3546-3557, 3665-3688). |
| 3678 | DECISION, TRUE never | `and then Spellings_Conflict (A, B)` | U | F5g | P7e-14 | Build_Option_Definitions spelling check: Has_Conflicting_Declaration (3564-3587) rejects every same-command pair that Spellings_Conflict could flag; the Add_* Pre (ads 716-796) use it: Conflict is always empty (read 3546-3557, 3665-3688). |
| 3683 | STATEMENT, not executed | `else String_Types."&" (String'("-"), From_Character (Args.G...` | U | F5g | P7e-14 | Build_Option_Definitions spelling check: Has_Conflicting_Declaration (3564-3587) rejects every same-command pair that Spellings_Conflict could flag; the Add_* Pre (ads 716-796) use it: Conflict is always empty (read 3546-3557, 3665-3688). |
| 3684 | STATEMENT, not executed | `exit;` | U | F5g | P7e-14 | Build_Option_Definitions spelling check: Has_Conflicting_Declaration (3564-3587) rejects every same-command pair that Spellings_Conflict could flag; the Add_* Pre (ads 716-796) use it: Conflict is always empty (read 3546-3557, 3665-3688). |
| 3810 | DECISION, TRUE never | `Length (Conflict) > 0 or else Cmd.Path_Length (Path) >= Cmd...` | R | F5j | P7d | R: path depth cap Max_Path_Depth (the conflict arm is dead, F5g). |
| 3816 | DECISION, TRUE never | `Cmd.Is_Topic_Mode (Cmd.Get_Command (Root_Cmd.Registry, Leaf...` | R | F5j | P7d | R: topic leaf with further words (P7d-2e). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3848 | CONDITION, no independent influence | `or else (Short /= Character_Type'Val (0) and then Args.Get_...` | R | D-h | P7e-12 (D-h) | R: Builtin_Shadowed short arm needs a user flag shadowing a built-in at a sub-level (D-h tests). |
| 3874 | CONDITION, no independent influence | `Str_Vec.Is_Empty (Raw_Argv)` | U | F5e | P7e-14 | Process_Early_Exit: Args_Vector = Bind_Shortcuts (Raw_Argv) (6956). On empty input Bind_Shortcuts returns the empty clone (499-500, Clone_Argv 471-479), so Arg_Count > 0 implies Raw_Argv non-empty. The single caller is 7325. Mechanism: drop the conjunct. |
| 3893 | CONDITION, no independent influence | `and then Builtin_Shadowed (Root_Cmd, Path, Level, "", Versi...` | R | D-h | P7e-12 (D-h) | R: blanking of -V at a sub-level (D-h, P7e-12). |
| 3893 | CONDITION, no independent influence | `and then Builtin_Shadowed (Root_Cmd, Path, Level, "", Versi...` | R | D-h | P7e-12 (D-h) | R: blanking of -V at a sub-level (D-h, P7e-12). |
| 3893 | CONDITION, no independent influence | `and then Builtin_Shadowed (Root_Cmd, Path, Level, "", Versi...` | R | D-h | P7e-12 (D-h) | R: blanking of -V at a sub-level (D-h, P7e-12). |
| 3893 | CONDITION, no independent influence | `and then Builtin_Shadowed (Root_Cmd, Path, Level, "", Versi...` | R | D-h | P7e-12 (D-h) | R: blanking of -V at a sub-level (D-h, P7e-12). |
| 3893 | CONDITION, no independent influence | `and then Builtin_Shadowed (Root_Cmd, Path, Level, "", Versi...` | R | D-h | P7e-12 (D-h) | R: blanking of -V at a sub-level (D-h, P7e-12). |
| 3911 | CONDITION, no independent influence | `and then String_Types."=" (Str_Vec.Element (Raw_Argv, 1), T...` | R | F5j | P7d | R: dump surface, raw first token (REQ-IRJSON-008). |
| 4043 | CONDITION, no independent influence | `and then (K = Cmd.Path_Length (Current_Path_Ids) or else Ar...` | R | F5j | P7d | R: option scope inheritance and path length (P7d-2e). |
| 4043 | CONDITION, no independent influence | `and then (K = Cmd.Path_Length (Current_Path_Ids) or else Ar...` | R | F5j | P7d | R: option scope inheritance and path length (P7d-2e). |
| 4076 | DECISION, FALSE never | `Loc.Value.Arg > 0` | R | F5j | P7d | R: value or node location from env / default (P7d-2f). |
| 4101 | CONDITION, no independent influence | `and then Args.Is_Sensitive (Current_Root.Custom_Args.Args (...` | R | F5j | P7d | R: value or node location from env / default (P7d-2f). |
| 4101 | CONDITION, no independent influence | `and then Args.Is_Sensitive (Current_Root.Custom_Args.Args (...` | R | F5j | P7d | R: value or node location from env / default (P7d-2f). |
| 4101 | CONDITION, no independent influence | `and then Args.Is_Sensitive (Current_Root.Custom_Args.Args (...` | R | F5j | P7d | R: value or node location from env / default (P7d-2f). |
| 4107 | DECISION, FALSE never | `Node.Arg_Data.Loc.Arg > 0` | R | F5j | P7d | R: value or node location from env / default (P7d-2f). |
| 4152 | DECISION, FALSE never | `Token < Natural (Current_Run.Argv.Length)` | U | F5e | P7e-14 | Register_Sensitive_Tokens: the redacted tokens are AST locations of the words (Loc.Arg >= 1, gated by > 0 at 4098 and 4107). Current_Run.Argv = program name + Args_Vector (7122-7126), so Token < Length (Argv) iff Loc.Arg <= length of Args_Vector, which holds for locations of the lexer over that vector (ast.ads:353, 394). |
| 4182 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 4184 | DECISION, FALSE never | `J > 0 and then Index <= Natural (Run_Locations (J).Length)` | U | F5e | P7e-14 | Help_Word_Loc: the only caller is 2762, with Index from the help path values (2709-2713). Each value of that handle is bound through Bind_One_Value, which appends a Run_Locations entry first (5326); the per-run state is reset (Reset_Run_State 6416-6419; Run_Locations cleared 7129-7131). The help handle is registered (3072-3081), so J > 0. Mechanism: Pre Index <= Run_Locations (J).Length. |
| 4187 | STATEMENT, not executed | `return Aclida.CLI.Parsing.No_Loc;` | U | F5e | P7e-14 | Help_Word_Loc: `return No_Loc` follows the 4184 test; dead with it. |
| 4214 | CONDITION, no independent influence | `Length (Env_Name) > 0` | R | F5j | P7d | R: env name length (P7d-2f). |
| 4270 | DECISION, TRUE never | `Source = Aclida.CLI.Value_Source.Default` | R | F5j | P7d | R: value from default source (P7d-2f). |
| 4277 | STATEMENT, not executed | `Default => To_String_Type ("the value is the default of ") ...` | R | F5j | P7d | R: value from default source (P7d-2f). |
| 4295 | CONDITION, no independent influence | `J <= Root_Cmd.Custom_Args.Count` | U | F5e | P7e-14 | Point_At_Argument: every caller passes J in 1..Count: 6704 (J = Index_Of, guarded by J > 0 at 6703); 4774, 4789, 4859 (Conds / Fault filled at 4582-4589 from J = Index_Of > 0); 5598 (inside the `Target in 1..Count` branch at 5552); 8250, 8410 (loop 8206). `J <= Count` is always TRUE. |
| 4299 | DECISION, FALSE never | `Last.Value.Arg > 0` | R | F5j | P7d | R: last value / word location (P7d-2f). |
| 4304 | STATEMENT, not executed | `elsif Last.Word.Arg > 0` | R | F5j | P7d | R: last value / word location (P7d-2f). |
| 4305 | STATEMENT, not executed | `Diag.Add_Span (D, Span_Of (Last.Word, Kind, Label));` | R | F5j | P7d | R: last value / word location (P7d-2f). |
| 4308 | DECISION, FALSE never | `J <= Root_Cmd.Custom_Args.Count` | U | F5e | P7e-14 | Point_At_Argument: same callers as 4295; the elsif is reached only when J <= Count is FALSE, which never happens. |
| 4338 | DECISION, FALSE never | `String_Types.Environment.Env_Exists (Var_Name)` | R | F5j | P7d | Public path: the default of a standalone env variable (6378-6393, llr_17_env.26) is validated after the env loop; a default rejected by its validator, with the variable unset, reaches Env_Validation_Error (6393) with Env_Exists FALSE. Test: standalone env variable, invalid default, variable unset. |
| 4401 | DECISION, FALSE never | `Loc.Arg + 1 in 1 .. Natural (Current_Run.Argv.Length)` | U | F5e | P7e-14 | Loc_Text: the only caller is Typed_Name_Of (4455), guarded by Last.Word.Arg > 0 (4454). Word locations are argv tokens (Arg <= length of Args_Vector), so Arg + 1 is in 1 .. Length (Current_Run.Argv). Env values never reach Loc_Text (no Run_Locations entry is appended for them). Mechanism: drop the range test. |
| 4419 | CONDITION, no independent influence | `Is_Long_Spelling (Long)` | R | F5j | P7d | R: Typed_Name long spelling (FUNC-DIAG-010). |
| 4429 | CONDITION, no independent influence | `Length (Spelling) = 2` | R | F5j | P7d | R: Typed_Name length-2 spelling (P7d-2f). |
| 4429 | CONDITION, no independent influence | `Current_Root /= null` | U | F5b | P7e-14 | Current_Root /= null: Current_Root is set at 7114 before any handler runs (F5b); the FALSE arm of the null test is dead (read 1183-1232, 7100-7122). |
| 4435 | DECISION, FALSE never | `and then To_String_Type ("-") & From_Character (Args.Get_Sh...` | R | F5j | P7d | R: Typed_Name short spelling (P7d-2f). |
| 4454 | DECISION, FALSE never | `Last.Word.Arg > 0` | R | F5j | P7d | R: Typed_Name_Of last occurrence word (P7d-2f). |
| 4465 | DECISION, FALSE never | `Index_Of (Current_Root, Arg) > 0` | U | F5e | P7e-14 | Arity_Error: Index_Of > 0 at every caller: 8248 and 8298 (loop 8206, Reg_Arg 8208); 5877 (behind Args.Is_Option, 5868); 5991 (behind Repeatable, which requires Is_Option, 5919-5920 and 5984). Env variables are not options (standalone entities, Env_Entities 1689). |
| 4484 | DECISION, TRUE never | `Run_Locations (J).Is_Empty` | R | F5j | P7d | R: run locations empty or last word (P7d-2f). |
| 4485 | STATEMENT, not executed | `return 0;` | R | F5j | P7d | R: run locations empty or last word (P7d-2f). |
| 4490 | DECISION, FALSE never | `Last.Word.Arg > 0` | R | F5j | P7d | R: run locations empty or last word (P7d-2f). |
| 4509 | DECISION, FALSE never | `Last.Word.Arg > 0` | R | F5j | P7d | R: last word of a conversion failure (P7d-2f). |
| 4571 | DECISION, FALSE never | `Rule.Condition /= null` | R | F5j | P7d | R: constraint rule condition / effect (P7d-2g). |
| 4575 | DECISION, FALSE never | `Rule.Effect /= null` | R | F5j | P7d | R: constraint rule condition / effect (P7d-2g). |
| 4609 | CONDITION, no independent influence | `Rule.Condition /= null` | R | F5j | P7d | R: constraint condition / forbidden / missing counts (llr_15_diagnostics.7). |
| 4609 | CONDITION, no independent influence | `N_Forbidden > 0` | R | F5j | P7d | R: constraint condition / forbidden / missing counts (llr_15_diagnostics.7). |
| 4609 | CONDITION, no independent influence | `N_Missing > 0` | R | F5j | P7d | R: constraint condition / forbidden / missing counts (llr_15_diagnostics.7). |
| 4727 | CONDITION, no independent influence | `Has_Value_Role` | R | F5j | P7d | R: Has_Value_Role (P7d-2g). |
| 4737 | DECISION, TRUE never | `N_Conds >= 1 and then Has_Value_Role` | R | D-e | P7e-11 (D-e) | R: value-condition wording, condition named first (D-e, llr_15_diagnostics.7). |
| 4748 | STATEMENT, not executed | `& To_String_Type (" is not allowed")));` | R | D-e | P7e-11 (D-e) | R: value-condition wording, condition named first (D-e, llr_15_diagnostics.7). |
| 4754 | DECISION, TRUE never | `Has_Value_Role and then not Condition_Shown and then Length...` | R | D-e | P7e-11 (D-e) | R: value-condition wording, condition named first (D-e, llr_15_diagnostics.7). |
| 4764 | STATEMENT, not executed | `& Aclida.CLI.Validation.Concrete_Conditions.Rule_Text (Rule...` | R | D-e | P7e-11 (D-e) | R: value-condition wording, condition named first (D-e, llr_15_diagnostics.7). |
| 4770 | DECISION, FALSE never | `K = 1` | R | D-c | P7e-11 (D-c) | R: primary span by rule order, not command-line order (D-c). |
| 4789 | DECISION, TRUE never | `K = 1 and then not Condition_Shown` | R | D-c | P7e-11 (D-c) | R: primary span by rule order, not command-line order (D-c). |
| 4795 | DECISION, FALSE never | `K = 1 and then not Condition_Shown` | R | D-c | P7e-11 (D-c) | R: primary span by rule order, not command-line order (D-c). |
| 4920 | DECISION, TRUE never | `Node.Flag_Data.Is_Long and then not Node.Flag_Data.Present` | R | F5j | P7d | R: negated long flag `--no-x` (P7d-2h). |
| 4921 | STATEMENT, not executed | `return String_Types."&" (String'("no-"), AST.Get_Name (Node...` | R | F5j | P7d | R: negated long flag `--no-x` (P7d-2h). |
| 4960 | CONDITION, no independent influence | `or else String_Types."=" (Name, To_String_Type ("version"));` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4965 | CONDITION, no independent influence | `or else (Version_Short /= NUL and then Element (Name, 1) = ...` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4965 | CONDITION, no independent influence | `or else (Version_Short /= NUL and then Element (Name, 1) = ...` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4991 | CONDITION, no independent influence | `and then Args.Get_Short_Name (Reg_Arg) = Element (Name, 1);` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4991 | CONDITION, no independent influence | `and then Args.Get_Short_Name (Reg_Arg) = Element (Name, 1);` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4995 | DECISION, FALSE never | `and then not Args.Has_Negation_Suppressed (Reg_Arg);` | R | D-h | P7e-12 (D-h) | R: user flag named version / help / short built-in (D-h tests). |
| 4997 | CONDITION, no independent influence | `Length (Name) > 0` | R | F5j | P7d | R: name length in Bind_Node_Levels (P7d-2h). |
| 5014 | CONDITION, no independent influence | `Path_Len = 0` | U | F5e | P7e-14 | Bind_Node_Levels: Path = Resolution.Path (7475). Path_Leaf (Resolution.Path) (Pre Path_Length > 0, command.ads:631-632) is evaluated at 7461, in the resolution-success block before the call at 7472. Mechanism: Pre Path_Length > 0 on the internal helper. |
| 5060 | CONDITION, no independent influence | `or else Path_Depth (Path, Root_Cmd.Custom_Args.Args (Start_...` | R | F5j | P7d | R: out-of-scope first token (llr_8_parse.41). |
| 5066 | DECISION, FALSE never | `First_Out_Of_Scope = 0` | R | F5j | P7d | R: out-of-scope first token (llr_8_parse.41). |
| 5118 | CONDITION, no independent influence | `Next_Positional_Index > 0` | U | F5e | P7e-14 | Sync_AST_To_Handles: dead term. Next_Positional_Index starts at Remaining_Args (5109) and only grows (5138). The single caller (7704) passes Resolution.Remaining_Args; Resolution is one constant, built at 7451-7452 as `Resolution_Success_Result (Classified_Path, Command_Words + 1)` with Command_Words : Natural (7266), so the value is >= 1 (Resolve_Command and Resolve_Arguments, command.adb:497-648, are not on this path; their values are also >= 1). `> 0` is always TRUE. The `else 0` arm is reachable (argv empty: 1 > Argument_Count = 0), through the second term only. Mechanism: Remaining_Args : Positive (or a Pre) and drop the term. |
| 5323 | DECISION, FALSE never | `Open_Entry > 0` | U | F5e | P7e-14 | Bind_One_Value: Open_Entry is 0 only when the occurrence has no log entry: reset at 5533, set at 5631 inside the 5624 guard. The log cannot be full (5624), so every Bind_One_Value sees Open_Entry > 0. Depends on 5624. |
| 5428 | CONDITION, no independent influence | `Pieces.Truncated` | U | F5e | P7e-14 | Bind_Option_Value: `Count = 1 and then not Truncated` never needs the second term. Truncated means Total > Limit, and the kept count is min (Total, Limit) = Limit = Max_Options + 1 >= 2 (alire.toml:23, Max_Extended_Options first = 1; context.ads:132). So Count = 1 implies not Truncated. Mechanism: drop the term. Note: the piece buffer is fed by caller data; the capacity rule belongs to KI-045 (capacities derived from input size). |
| 5434 | DECISION, TRUE never | `Is_Empty (Context_Overflow)` | R | F5j | P7d | R: context overflow empty (P7d-2h). |
| 5522 | DECISION, FALSE never | `Skip_Continuations and then Target in 1 .. Root_Cmd.Custom_...` | R | F5j | P7d | Public path: Skip_Continuations is TRUE after an occurrence that is not bound (Single repeat, 5617-5618), and the continuation values of that occurrence reach the `not Skip` FALSE arm. Test: a Single multi-value option repeated with a continuation value. |
| 5539 | DECISION, FALSE never | `Node.Kind = AST.Node_Flag and then Node.Flag_Data.Present` | R | F5j | P7d | R: flag present / repeated occurrence (P7d-2h). |
| 5570 | DECISION, FALSE never | `First_Repeat_Node = 0` | R | F5j | P7d | R: flag present / repeated occurrence (P7d-2h). |
| 5588 | DECISION, TRUE never | `Validator_Raised (Reg_Arg)` | R | F5j | P7d | R: validator raised, reserved diagnostic (llr_9_val.33). |
| 5589 | STATEMENT, not executed | `Append_Reserved (Diags, Validator_Error (Reg_Arg), Reserve);` | R | F5j | P7d | R: validator raised, reserved diagnostic (llr_9_val.33). |
| 5624 | DECISION, FALSE never | `Occurrence_Log.Last < Occurrence_Log.Entries'Last` | U | F5e | P7e-14 | Occurrence_Log: Entries (1 .. AST.Max_Nodes) (4889-4896) and the tree holds at most Max_Nodes nodes (ast.ads:353, 394; Append Pre at 424). A logged occurrence is an option node of that tree, so the FALSE arm needs the (Max_Nodes + 1)-th option. The capacity is derived from the tree bound, which caller data drives: link to KI-045 (capacities derived from input size). |
| 5693 | CONDITION, no independent influence | `or else Args.Get_Value_Source (Entity) = Aclida.CLI.Value_S...` | R | F5j | P7d | R: env entity source scope (llr_17_env.15). |
| 5693 | CONDITION, no independent influence | `or else Args.Get_Value_Source (Entity) = Aclida.CLI.Value_S...` | R | F5j | P7d | R: env entity source scope (llr_17_env.15). |
| 5717 | DECISION, TRUE never | `Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome)` | R | F5j | P7d | R: invalid env value (llr_17_env.15). |
| 5718 | STATEMENT, not executed | `Append_Reserved (Diags, Env_Value_Error (Entity, Env_Name, ...` | R | F5j | P7d | R: invalid env value (llr_17_env.15). |
| 5760 | DECISION, FALSE never | `Stored` | R | F5j | P7d | R: Stored (P7d-2h). |
| 5828 | CONDITION, no independent influence | `Current /= Cmd.No_Command` | U | F5e | P7e-14 | Build_Declared_Path: the single caller (6071) passes Custom_Args owners, which are >= 1 (see 1955). Every parent chain reaches the root before No_Command, so the `Current /= No_Command` operand never decides. Mechanism: Cmd_Id : Command_Id and drop the operand. |
| 5957 | DECISION, FALSE never | `Length (Source_Label) > 0` | R | F5j | P7d | Public path: sensitive option with an invalid value from a configuration provider. Source_Label = the provider Name (Read_Name 6042-6052 returns the user Name unchecked; 6138-6148). An empty Name gives the FALSE arm. Test: sensitive option, provider Name "", invalid value. |
| 5988 | DECISION, TRUE never | `Result.Is_Valid` | R | F5j | P7d | R: arity error from provider or env (llr_20_shell.13). |
| 5990 | STATEMENT, not executed | `Reserve : constant Diag.Sequence_Number := Aclida.CLI.Recor...` | R | F5j | P7d | R: arity error from provider or env (llr_20_shell.13). |
| 5991 | STATEMENT, not executed | `D       : Diag.Diagnostic := Arity_Error (Entity, Result.Er...` | R | F5j | P7d | R: arity error from provider or env (llr_20_shell.13). |
| 5993 | STATEMENT, not executed | `Diag.Add_Note (D, Source_Note);` | R | F5j | P7d | R: arity error from provider or env (llr_20_shell.13). |
| 5994 | STATEMENT, not executed | `Append_Reserved (Diags, D, Reserve);` | R | F5j | P7d | R: arity error from provider or env (llr_20_shell.13). |
| 6075 | CONDITION, no independent influence | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6119 | DECISION, TRUE never | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6139 | DECISION, TRUE never | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6154 | DECISION, TRUE never | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6162 | DECISION, TRUE never | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6164 | DECISION, TRUE never | `Raised` | R | F5j | P7d | R: provider raising in Bind_Config_Providers (llr_20_shell.13/.57). |
| 6389 | DECISION, TRUE never | `Validator_Raised (Entity)` | R | F5j | P7d | R: validator raised on a default (llr_9_val.33). |
| 6390 | STATEMENT, not executed | `Append_Reserved (Diags, Validator_Error (Entity), Reserve);` | R | F5j | P7d | R: validator raised on a default (llr_9_val.33). |
| 6503 | CONDITION, no independent influence | `and then Node_Target (Node_Index - 1) in 1 .. Root_Cmd.Cust...` | R | F5j | P7d | R: Build_Unexpected_Argument, collector mode (llr_15_diagnostics.13). |
| 6503 | CONDITION, no independent influence | `and then Node_Target (Node_Index - 1) in 1 .. Root_Cmd.Cust...` | R | F5j | P7d | R: Build_Unexpected_Argument, collector mode (llr_15_diagnostics.13). |
| 6514 | CONDITION, no independent influence | `and then AST.Element (Tree.Nodes, Start).Option_Data.Is_Con...` | R | F5j | P7d | R: Build_Unexpected_Argument, collector mode (llr_15_diagnostics.13). |
| 6677 | CONDITION, no independent influence | `and then Sub_Id_Ext /= Root_Cmd.Builtins.Dump_Id` | R | F5j | P7d | R: Has_Application_Subcommand (llr_12_help.30). |
| 6677 | CONDITION, no independent influence | `and then Sub_Id_Ext /= Root_Cmd.Builtins.Dump_Id` | R | F5j | P7d | R: Has_Application_Subcommand (llr_12_help.30). |
| 6703 | DECISION, FALSE never | `J > 0` | R | F5j | P7d | R: pending point for a foreign handle (P7d-2i, medium confidence; not re-read). |
| 6759 | DECISION, FALSE never | `Translator_Records.Contains (Diag.Sequence (Diag.Element (R...` | R | F5j | P7d | R: reported non-translator diagnostic (P7d-2i). |
| 6768 | STATEMENT, not executed | `null;` | U | F5a | P7e-15b | handler of 6766 (Write_Pending_Translator_Records), body `null`: entered only if a framework call of the block raises; the block calls no user callback (P7d-2i, not re-read here). |
| 6859 | DECISION, FALSE never | `Diag."=" (Diag.Severity (D), Diag.Error)` | R | F5j | P7d | R: warning next to an error in the binding list; no LLR (P7d-2j). |
| 6987 | CONDITION, no independent influence | `Cmd.Path_Length (Path) > 0` | U | F5e | P7e-14 | Command_Id /= No_Command implies a non-empty path (Path_Leaf Pre Path_Length > 0, P7d-2j verified): the Path_Length conjunct is always TRUE; drop it (read 6984-6990). |
| 7061 | CONDITION, no independent influence | `Length (Name) = 1` | U | F5e | P7e-14 | short branch of Emit_Unknown_Option: the lexer emits one token per short character, so Length(Name) = 1 is always TRUE (P7d-2j verified; read 7056-7064). |
| 7275 | DECISION, FALSE never | `Arg in Levels'Range` | U | F5e | P7e-14 | Level_Of else-branch: an argv token Loc.Arg is always in Levels range (P7d-2j verified; read 7270-7278). |
| 7355 | DECISION, TRUE never | `Length (Shape_Conflict) > 0` | U | F5g | P7e-14 | Shape_Conflict block (end of Classify/Build): same invariant as 3671: Conflict is always empty, so the shape block is dead (read 7350-7360 by 3546-3688 invariant). |
| 7356 | STATEMENT, not executed | `Decide (Aclida.CLI.Recording.Take_Sequence);` | U | F5g | P7e-14 | Shape_Conflict block (end of Classify/Build): same invariant as 3671: Conflict is always empty, so the shape block is dead (read 7350-7360 by 3546-3688 invariant). |
| 7359 | STATEMENT, not executed | `("internal-error", To_String_Type ("conflicting declaration...` | U | F5g | P7e-14 | Shape_Conflict block (end of Classify/Build): same invariant as 3671: Conflict is always empty, so the shape block is dead (read 7350-7360 by 3546-3688 invariant). |
| 7360 | STATEMENT, not executed | `return Exit_Internal;` | U | F5g | P7e-14 | Shape_Conflict block (end of Classify/Build): same invariant as 3671: Conflict is always empty, so the shape block is dead (read 7350-7360 by 3546-3688 invariant). |
| 7580 | DECISION, FALSE never | `Is_Empty (First_Arg) and then String_Types.Element (First_A...` | R | D-k | P7e-13 (D-k) | R: empty first word after a command with sub-commands (D-k, one-line change). |
| 7881 | DECISION, FALSE never | `Builtin_Help_Short_Name (Root_Cmd, Resolved_Cmd_Id) /= Char...` | U | F5e | P7e-12 | Builtin_Help_Short_Name returns only '?' or 'h' (1593), never NUL: the FALSE arm is dead (read 7876-7894; grep 1593). Dead Character'Val(0) help-short guard, §0.1 2026-11-23. |
| 7892 | CONDITION, no independent influence | `and then AST.Has_Flag (Parse_Result.Tree, Resolved_Help_Sho...` | U | F5e | P7e-12 | Resolved_Help_Short_Str is never empty (guard 7881 always TRUE): the Length conjunct has no FALSE case (read 7876-7894). |
| 7897 | CONDITION, no independent influence | `and then AST.Has_Flag (Parse_Result.Tree, Version_Short_Str));` | R | D-h | P7e-12 (D-h) | R: bundled -V / sub-command version request (D-h). |
| 7906 | CONDITION, no independent influence | `Resolved_Cmd_Id = Root_Cmd.Root_Id` | R | D-h | P7e-12 (D-h) | R: bundled -V / sub-command version request (D-h). |
| 7973 | DECISION, TRUE never | `Diag.Has_Errors (Diags)` | R | D-b | P7e-10 (D-b) | R: recorded diagnostic lost after a raise or rejection (D-b). |
| 7980 | DECISION, TRUE never | `Diag.Has_Errors (Diags)` | R | D-b | P7e-10 (D-b) | R: recorded diagnostic lost after a raise or rejection (D-b). |
| 8118 | DECISION, FALSE never | `Loc.Arg in 1 .. Natural (Str_Vec.Length (Args_Vector))` | U | F5e | P7e-14 | Token_Text: the caller (8166) passes First.Word when Word.Arg > 0, else First.Value (8163-8165). Word.Arg > 0 for every Run_Locations entry from Bind_One_Value (Word_Loc = option name, 5326, 5479) and for positionals the Value location (5139, Word No_Loc). Loc.Arg is then in 1 .. Length (Args_Vector). Mechanism: drop the range test. |
| 8165 | DECISION, FALSE never | `First.Word.Arg > 0` | R | D-g | P7e-12 (D-g) | R: deprecated positional (D-g; no first word token). |
| 8581 | CONDITION, no independent influence | `and then Translator_Records.Contains (Reported_Number))` | R | D-a | P7e-10 (D-a) | R: finalizer error after a handler-chosen exit (D-a, llr_7_exit_codes.20). |
| 8654 | DECISION, TRUE never | `Exec_Result.Callback_Raised` | U | F5e | P7e-14 | the `when Exec_Callback_Error` arm: Exec_Callback_Error is built only in Raised_Callback_Result (execution.adb:283-287) with Callback_Raised => True, so `not Callback_Raised` is never TRUE (read 8640-8668, execution.adb 264-289). |
| 8655 | STATEMENT, not executed | `Emit_Diagnostic (Callback_Error_Diagnostic (Exec.Error_Mess...` | U | F5e | P7e-14 | dead statement of the 8654 branch (see 8654). |
| 8685 | STATEMENT, not executed | `Emit_Diagnostic (Diag.Error ("internal-error", Exception_Id...` | U | F5a | P7e-15b | body of the `when E : others` at 8681 (Run_Core): entered only by an exception escaping Run_Core; user callbacks end at their Try boundary (Hooks outcome Callback_Raised, 8548-8559). |
| 8686 | STATEMENT, not executed | `raise;` | U | F5a | P7e-15b | body of the `when E : others` at 8681 (Run_Core): entered only by an exception escaping Run_Core; user callbacks end at their Try boundary (Hooks outcome Callback_Raised, 8548-8559). |
| 8761 | DECISION, TRUE never | `Nested_Run_Rejected` | R | F5j | P7d | R: nested Run rejected (llr_1_cmd.18). |
| 8762 | STATEMENT, not executed | `return Exit_Internal;` | R | F5j | P7d | R: nested Run rejected (llr_1_cmd.18). |
| 8796 | STATEMENT, not executed | `Original : Ada.Exceptions.Exception_Occurrence;` | U | F5a | P7e-15b | body of the `when E : others` at 8790 (Run_With_Argv): entered only by an exception escaping Run_Core (see 8685). |
| 8798 | STATEMENT, not executed | `Ada.Exceptions.Save_Occurrence (Original, E);` | U | F5a | P7e-15b | body of the `when E : others` at 8790 (Run_With_Argv): entered only by an exception escaping Run_Core (see 8685). |
| 8800 | STATEMENT, not executed | `Finalize_Run (Exit_Internal);` | U | F5a | P7e-15b | body of the `when E : others` at 8790 (Run_With_Argv): entered only by an exception escaping Run_Core (see 8685). |
| 8811 | STATEMENT, not executed | `To_String_Type ("On_Finalize hook failed: ") & Exception_Id...` | U | F5a | P7e-15b | inside the handler 8802 (failing finalizer): Finalize_Run catches user On_Finalize raises through Execute_Hooks_At_Point (8734-8749), so only a framework defect reaches it. |
| 8814 | STATEMENT, not executed | `null;` | U | F5a | P7e-15b | body `null` of the inner `when others` at 8813 (swallows a failed report). |
| 8819 | STATEMENT, not executed | `Write_Pending_Translator_Records;` | U | F5a | P7e-15b | body of the `when E : others` at 8790 (Run_With_Argv): entered only by an exception escaping Run_Core (see 8685). |
| 8820 | STATEMENT, not executed | `Ada.Exceptions.Reraise_Occurrence (Original);` | U | F5a | P7e-15b | body of the `when E : others` at 8790 (Run_With_Argv): entered only by an exception escaping Run_Core (see 8685). |
| 8845 | CONDITION, no independent influence | `or else (Decided_By > 0 and then Lowest < Decided_By))` | R | F5j | P7d | R: translator-record exit (llr_7_exit_codes.20). |
| 8868 | DECISION, TRUE never | `Term.Buffered_Output_Lost (Active_Stdout.all) and then not ...` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8870 | CONDITION, no independent influence | `Term.Broken_Pipe (Active_Stderr.all)` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8871 | CONDITION, no independent influence | `Out_Lost` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8881 | DECISION, TRUE never | `Out_Lost` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8895 | DECISION, TRUE never | `Integer (Code) = Integer (Exit_Success)` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8896 | STATEMENT, not executed | `Code := Exit_Failure;` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8918 | DECISION, FALSE never | `Detail'Length > 0` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8925 | DECISION, FALSE never | `Detail'Length > 0` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8952 | DECISION, TRUE never | `or else Term.Buffered_Output_Lost (Active_Stderr.all)` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8954 | STATEMENT, not executed | `Code := Exit_Failure;` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8955 | DECISION, TRUE never | `Term.Broken_Pipe (Active_Stdout.all) or else Term.Broken_Pi...` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8956 | STATEMENT, not executed | `Code := Exit_Lost_Reader;` | R | F5j | P7d | R: stdout / stderr write and buffered-loss paths via a failing terminal double (llr_39_nfr.8/.9/.11). |
| 8964 | STATEMENT, not executed | `Run_In_Progress := False;` | U | F5a | P7e-15b | body of the `when others` at 8963 (Run_With_Argv): resets flags and re-raises. |
| 8965 | STATEMENT, not executed | `Leave_Translator_Run;` | U | F5a | P7e-15b | body of the `when others` at 8963 (Run_With_Argv): resets flags and re-raises. |
| 8966 | STATEMENT, not executed | `raise;` | U | F5a | P7e-15b | body of the `when others` at 8963 (Run_With_Argv): resets flags and re-raises. |
| 8977 | DECISION, TRUE never | `Nested_Run_Rejected` | R | F5j | P7d | R: nested Run rejected at the public Run (llr_1_cmd.18). |
| 8978 | STATEMENT, not executed | `return Exit_Internal;` | R | F5j | P7d | R: nested Run rejected at the public Run (llr_1_cmd.18). |
| 8985 | STATEMENT, not executed | `Str_Vec.Append (Raw_Argv, OS_Args.Argument (I));` | R | F5j | P7d | R: argv from process arguments (bbt or alr run). |
| 9038 | STATEMENT, not executed | `Active_Stdout := Saved_Stdout;` | U | F5a | P7e-15b | body of the `when others` at 9037 (Run): restores the terminals and re-raises. |
| 9039 | STATEMENT, not executed | `Active_Stderr := Saved_Stderr;` | U | F5a | P7e-15b | body of the `when others` at 9037 (Run): restores the terminals and re-raises. |
| 9040 | STATEMENT, not executed | `raise;` | U | F5a | P7e-15b | body of the `when others` at 9037 (Run): restores the terminals and re-raises. |
| 9102 | STATEMENT, not executed | `return Root.Completion_Enabled;` | R | F5j | P7d | R: Has_Completion (call it). |
| 9162 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |
| 9182 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |
| 9204 | DECISION, FALSE never | `Root.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |
| 9241 | CONDITION, no independent influence | `Running_Builtins.Completion_Shell_Arg /= null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9243 | DECISION, FALSE never | `Current_Root /= null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9246 | CONDITION, no independent influence | `and then Args.Is_Set (Running_Builtins.Completion_Install_F...` | R | F5j | P7d | R: install flag set (P7d-2m). |
| 9278 | DECISION, FALSE never | `Exists (Path_Str)` | R | F5j | P7d | R: existing completion file (P7d-2m). |
| 9305 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9306 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9307 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9343 | DECISION, FALSE never | `Detection.Status = Shell_Detect.Not_Detected` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9366 | STATEMENT, not executed | `elsif Detection.Status = Shell_Detect.Unrecognized_Shell` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9378 | STATEMENT, not executed | `& To_String_Type (" is not supported")));` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9386 | STATEMENT, not executed | `Default => To_String_Type ("supported shells: ") & Supporte...` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9387 | STATEMENT, not executed | `Builtin_Failure (Context, D);` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9389 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9390 | STATEMENT, not executed | `elsif Detection.Status = Shell_Detect.Unsupported_Version` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9404 | STATEMENT, not executed | `& To_String_Type (" is not supported")));` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9416 | STATEMENT, not executed | `& Detection.Backend.Minimum_Version));` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9417 | STATEMENT, not executed | `Builtin_Failure (Context, D);` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9419 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9423 | STATEMENT, not executed | `Term.Emit (Active_Stdout.all, Term.Plain (Detection.Backend...` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9424 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9436 | DECISION, TRUE never | `Selected = null` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9450 | STATEMENT, not executed | `& To_String_Type (" is not supported"))));` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9451 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9470 | DECISION, TRUE never | `Resolved.Status = Shell_Backend.Undeterminable or else Is_E...` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9479 | STATEMENT, not executed | `Default => To_String_Type ("cannot find the installation pa...` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9487 | STATEMENT, not executed | `Default => To_String_Type ("set the environment variable 'H...` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9488 | STATEMENT, not executed | `Builtin_Failure (Context, D);` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9490 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: shell detection, backend and install path (llr_20_shell.31/.45/.46). |
| 9503 | DECISION, FALSE never | `Running_Builtins.Complete_Words_Arg /= null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9508 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9509 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9510 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9513 | DECISION, TRUE never | `Arg_Count = 0` | R | F5j | P7d | R: Arg_Count = 0 (llr_20_shell.28). |
| 9515 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: Arg_Count = 0 (llr_20_shell.28). |
| 9593 | CONDITION, no independent influence | `Shell_Registry.Length (Current_Root.Shell_Backends) > 0` | R | F5j | P7d | R: shell registry empty / no selected backend (P7d-2m). |
| 9597 | DECISION, FALSE never | `Selected /= null` | R | F5j | P7d | R: shell registry empty / no selected backend (P7d-2m). |
| 9622 | DECISION, TRUE never | `Current_Root = null` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9623 | STATEMENT, not executed | `Builtin_Failure (Context, No_Root_Error);` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9624 | STATEMENT, not executed | `return;` | U | F5b | P7e-14 | Current_Root (set at 7114 in Run_Core before any handler runs) or a Running_Builtins handle (set at builtin registration): the null arm is dead; the handlers and Lookup_* callbacks are body-private and reached only from Run_Core (read 1183-1232, 7100-7122, grep). |
| 9637 | DECISION, FALSE never | `Current_Root.Builtins.Dump_Id /= Cmd.No_Command` | R | F5j | P7d | R: dump Dump_Id, version and help flags absent (llr_21_command_ir_json_dump.11). |
| 9643 | DECISION, FALSE never | `Current_Root.Custom_Args.Args (I).Arg /= null` | U | F5e | P7e-14 | Dump: entries 1..Custom_Args.Count store non-null handles: Add_Argument takes Argument_Access (1653); builtins store Create_Argument results (3080, 9164, 9185, 9207, 10075, 10090). Mechanism: drop the test (the nullable type is for unused slots only). |
| 9657 | DECISION, FALSE never | `Current_Root.Version_Flag /= null and then Input.Count < Se...` | R | F5j | P7d | R: dump Dump_Id, version and help flags absent (llr_21_command_ir_json_dump.11). |
| 9670 | DECISION, FALSE never | `Current_Root.Help_Flag /= null` | R | F5j | P7d | R: dump Dump_Id, version and help flags absent (llr_21_command_ir_json_dump.11). |
| 9716 | DECISION, FALSE never | `P /= null` | U | F5e | P7e-14 | Dump value providers: Value_Providers are appended only by Register_Value_Provider (1796, 1802), which takes Value_Provider_Access (not null: value_providers.ads:302; root_command.ads:391, 406). `P /= null` is always TRUE. |
| 9727 | DECISION, FALSE never | `P /= null` | U | F5e | P7e-14 | Dump shortcut providers: appended only at 10021 by Register_Shortcut_Provider, which takes Shortcut_Provider_Access (not null: shortcuts.ads:130; root_command.ads:507, 515, 531). `P /= null` is always TRUE. |
| 9793 | DECISION, FALSE never | `E.Command_Id /= Cmd.No_Command` | U | F5e | P7e-14 | Dump examples: Command_Example.Command_Id comes from Add_Example, whose Id is Command_Id (1..Max, command.ads:113; root_command.ads:1656-1658), stored at 2470. No_Command cannot be stored: the test is always TRUE. |
| 9967 | DECISION, FALSE never | `Alias = Tok` | R | F5j | P7d | R: Register_Shortcut_Provider alias, raising provider, existing token (llr_20_shell.19/.59). |
| 9999 | DECISION, TRUE never | `Call_Raised` | R | F5j | P7d | R: Register_Shortcut_Provider alias, raising provider, existing token (llr_20_shell.19/.59). |
| 10000 | STATEMENT, not executed | `Refuse (Call_Name, Call_Message);` | R | F5j | P7d | R: Register_Shortcut_Provider alias, raising provider, existing token (llr_20_shell.19/.59). |
| 10001 | STATEMENT, not executed | `return;` | R | F5j | P7d | R: Register_Shortcut_Provider alias, raising provider, existing token (llr_20_shell.19/.59). |
| 10004 | DECISION, FALSE never | `Shr.Token (Existing_Entries, J) = Tok` | R | F5j | P7d | R: Register_Shortcut_Provider alias, raising provider, existing token (llr_20_shell.19/.59). |
| 10072 | DECISION, FALSE never | `Self.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |
| 10087 | DECISION, FALSE never | `Self.Custom_Args.Count < Max_Custom_Args` | U | F5d | P7e-15a | builtin registration guard `Count < Max_Custom_Args`: bounded by the number of builtin registrations (BUILTIN_DECLARATIONS = 6); P7e-15a checks the count before the guard goes. |

## 3. The 27 revision-1 DECISION rows: resolved

Each row was resolved by reading the code at HEAD and the callers (Serena symbol lookups, greps, and reads of the lines cited). No row remains DECISION: the question was answered by the code, so none needs a human answer and no framework comparison applies. Where this pass departs from the review proposal, the row says so and gives the proof.

| Line | Verdict | Family | Sub-lot | Proof (HEAD) |
|---|---|---|---|---|
| 723 | U | F5e | P7e-14 | Failure_Exit_Code: the fallback after the loop is unreachable: its 3 callers hold an error. 740 (loop found an Error, 737-740); 7965 (guard `Diag.Has_Errors` at 7962); 8483 (guard `Diag.Has_Errors` at 8459). Mechanism: internal Pre Diag.Has_Errors (Diags) (Off unit, internal Pre allowed). |
| 770 | R | F5h | P7e-4b (Q4 rule) | Public path: a translator returning "" for msgid "a hook stopped the run at {0}" reaches Emit_Hook_Rejection through the default of hooks.adb:381-383 (a hook Error without message). Consult returns the translator result unchecked (aclida-cli-i18n-call_sites.adb:63-80, 115-146; aclida-cli-i18n.adb:83-90). The review reasoning (channel guarantee) covers the default only, not an empty translation. P7e-4b (empty translation -> default) makes the guard dead afterwards. |
| 1736 | U | F5e | P7e-14 | Is_Strict_Ancestor: every parent link names a registered command: Add_Subcommand Pre Parent <= Count and Post Child = Count (aclida-cli-command.ads:578-587); Is_Registered_Command = Id <= Count (root_command.adb:1725-1726); the count only grows. The descendant is registered at each caller (1754, 1997). Mechanism: drop the parent-side test (or Pre on the descendant). |
| 1955 | U | F5e | P7e-14 | Is_Visible_Argument: every Custom_Args owner is the root (Root_Id, 1659, 1669, 1680) or a registered command (1849, 1860, 1872, 3081, 9165, 9185, 9207, 10075, 10090); Command_Id is 1..Max (command.ads:113), so the owner is never No_Command. Mechanism: drop the test (or narrow Custom_Arg_Entry.Command_Id). |
| 1986 | U | F5e | P7e-14 | Any_Unreachable: handle vectors receive only non-null handles. Condition_Interface appends only under `Arg /= null` (aclida-cli-validation-condition_interface.adb:103-104); the other appends take Argument_Access, which is not null (aclida-cli-arguments.ads:158; concrete_effects.ads:49; constrained-strings.ads:1293). `H /= null` is always TRUE. |
| 3874 | U | F5e | P7e-14 | Process_Early_Exit: Args_Vector = Bind_Shortcuts (Raw_Argv) (6956). On empty input Bind_Shortcuts returns the empty clone (499-500, Clone_Argv 471-479), so Arg_Count > 0 implies Raw_Argv non-empty. The single caller is 7325. Mechanism: drop the conjunct. |
| 4152 | U | F5e | P7e-14 | Register_Sensitive_Tokens: the redacted tokens are AST locations of the words (Loc.Arg >= 1, gated by > 0 at 4098 and 4107). Current_Run.Argv = program name + Args_Vector (7122-7126), so Token < Length (Argv) iff Loc.Arg <= length of Args_Vector, which holds for locations of the lexer over that vector (ast.ads:353, 394). |
| 4184 | U | F5e | P7e-14 | Help_Word_Loc: the only caller is 2762, with Index from the help path values (2709-2713). Each value of that handle is bound through Bind_One_Value, which appends a Run_Locations entry first (5326); the per-run state is reset (Reset_Run_State 6416-6419; Run_Locations cleared 7129-7131). The help handle is registered (3072-3081), so J > 0. Mechanism: Pre Index <= Run_Locations (J).Length. |
| 4187 | U | F5e | P7e-14 | Help_Word_Loc: `return No_Loc` follows the 4184 test; dead with it. |
| 4295 | U | F5e | P7e-14 | Point_At_Argument: every caller passes J in 1..Count: 6704 (J = Index_Of, guarded by J > 0 at 6703); 4774, 4789, 4859 (Conds / Fault filled at 4582-4589 from J = Index_Of > 0); 5598 (inside the `Target in 1..Count` branch at 5552); 8250, 8410 (loop 8206). `J <= Count` is always TRUE. |
| 4308 | U | F5e | P7e-14 | Point_At_Argument: same callers as 4295; the elsif is reached only when J <= Count is FALSE, which never happens. |
| 4338 | R | F5j | P7d | Public path: the default of a standalone env variable (6378-6393, llr_17_env.26) is validated after the env loop; a default rejected by its validator, with the variable unset, reaches Env_Validation_Error (6393) with Env_Exists FALSE. Test: standalone env variable, invalid default, variable unset. |
| 4401 | U | F5e | P7e-14 | Loc_Text: the only caller is Typed_Name_Of (4455), guarded by Last.Word.Arg > 0 (4454). Word locations are argv tokens (Arg <= length of Args_Vector), so Arg + 1 is in 1 .. Length (Current_Run.Argv). Env values never reach Loc_Text (no Run_Locations entry is appended for them). Mechanism: drop the range test. |
| 4465 | U | F5e | P7e-14 | Arity_Error: Index_Of > 0 at every caller: 8248 and 8298 (loop 8206, Reg_Arg 8208); 5877 (behind Args.Is_Option, 5868); 5991 (behind Repeatable, which requires Is_Option, 5919-5920 and 5984). Env variables are not options (standalone entities, Env_Entities 1689). |
| 5014 | U | F5e | P7e-14 | Bind_Node_Levels: Path = Resolution.Path (7475). Path_Leaf (Resolution.Path) (Pre Path_Length > 0, command.ads:631-632) is evaluated at 7461, in the resolution-success block before the call at 7472. Mechanism: Pre Path_Length > 0 on the internal helper. |
| 5118 | U | F5e | P7e-14 | Sync_AST_To_Handles: the term `Next_Positional_Index > 0` is dead. Next_Positional_Index starts at Remaining_Args (5109) and only grows (5138). The single caller (7704) passes Resolution.Remaining_Args; Resolution is one constant, built at 7451-7452 as `Resolution_Success_Result (Classified_Path, Command_Words + 1)` with Command_Words : Natural (7266), so the value is >= 1 (Resolve_Command and Resolve_Arguments, command.adb:497-648, are not on this path; their values are also >= 1: a Positive Arg_Index or the constant 1). `> 0` is always TRUE. The `else 0` arm is reachable (argv empty: 1 > Argument_Count = 0, optional positional), through the second term only, so the arm needs no test for the first. Mechanism: Remaining_Args : Positive on Sync_AST_To_Handles (or a Pre) and drop the term. |
| 5323 | U | F5e | P7e-14 | Bind_One_Value: Open_Entry is 0 only when the occurrence has no log entry: reset at 5533, set at 5631 inside the 5624 guard. The log cannot be full (5624), so every Bind_One_Value sees Open_Entry > 0. Depends on 5624. |
| 5428 | U | F5e | P7e-14 | Bind_Option_Value: `Count = 1 and then not Truncated` never needs the second term. Truncated means Total > Limit, and the kept count is min (Total, Limit) = Limit = Max_Options + 1 >= 2 (alire.toml:23, Max_Extended_Options first = 1; context.ads:132). So Count = 1 implies not Truncated. Mechanism: drop the term. Note: the piece buffer is fed by caller data; the capacity rule belongs to KI-045 (capacities derived from input size). |
| 5522 | R | F5j | P7d | Public path: Skip_Continuations is TRUE after an occurrence that is not bound (Single repeat, 5617-5618), and the continuation values of that occurrence reach the `not Skip` FALSE arm. Test: a Single multi-value option repeated with a continuation value. |
| 5624 | U | F5e | P7e-14 | Occurrence_Log: Entries (1 .. AST.Max_Nodes) (4889-4896) and the tree holds at most Max_Nodes nodes (ast.ads:353, 394; Append Pre at 424). A logged occurrence is an option node of that tree, so the FALSE arm needs the (Max_Nodes + 1)-th option. The capacity is derived from the tree bound, which caller data drives: link to KI-045 (capacities derived from input size). |
| 5828 | U | F5e | P7e-14 | Build_Declared_Path: the single caller (6071) passes Custom_Args owners, which are >= 1 (see 1955). Every parent chain reaches the root before No_Command, so the `Current /= No_Command` operand never decides. Mechanism: Cmd_Id : Command_Id and drop the operand. |
| 5957 | R | F5j | P7d | Public path: sensitive option with an invalid value from a configuration provider. Source_Label = the provider Name (Read_Name 6042-6052 returns the user Name unchecked; 6138-6148). An empty Name gives the FALSE arm. Test: sensitive option, provider Name "", invalid value. |
| 8118 | U | F5e | P7e-14 | Token_Text: the caller (8166) passes First.Word when Word.Arg > 0, else First.Value (8163-8165). Word.Arg > 0 for every Run_Locations entry from Bind_One_Value (Word_Loc = option name, 5326, 5479) and for positionals the Value location (5139, Word No_Loc). Loc.Arg is then in 1 .. Length (Args_Vector). Mechanism: drop the range test. |
| 9643 | U | F5e | P7e-14 | Dump: entries 1..Custom_Args.Count store non-null handles: Add_Argument takes Argument_Access (1653); builtins store Create_Argument results (3080, 9164, 9185, 9207, 10075, 10090). Mechanism: drop the test (the nullable type is for unused slots only). |
| 9716 | U | F5e | P7e-14 | Dump value providers: Value_Providers are appended only by Register_Value_Provider (1796, 1802), which takes Value_Provider_Access (not null: value_providers.ads:302; root_command.ads:391, 406). `P /= null` is always TRUE. |
| 9727 | U | F5e | P7e-14 | Dump shortcut providers: appended only at 10021 by Register_Shortcut_Provider, which takes Shortcut_Provider_Access (not null: shortcuts.ads:130; root_command.ads:507, 515, 531). `P /= null` is always TRUE. |
| 9793 | U | F5e | P7e-14 | Dump examples: Command_Example.Command_Id comes from Add_Example, whose Id is Command_Id (1..Max, command.ads:113; root_command.ads:1656-1658), stored at 2470. No_Command cannot be stored: the test is always TRUE. |

Departures from the review proposal (r1): 4401 (proposed R, here U: Loc_Text only gets word locations); 5428 (proposed R, here U: the `Truncated` term is dead when Count = 1); 5624 (proposed R, here U: the log is sized to the tree node bound); 4338 (proposed U, here R: the default path of a standalone env variable reaches it with the variable unset); 5522 (proposed U, here R: a Single repeated option sets Skip_Continuations); 5957 (proposed U, here R: a provider Name may be empty); 770 (proposed U, here R: an empty translation is not checked); 5118 (proposed R, here U: Remaining_Args is >= 1 at the single caller, so the `> 0` term is dead; the `else 0` arm is reached through the other term). The other 19 proposals are confirmed by the code (the 19 U rows).

## 4. `when others` and catch-all blocks (study section B.5)

Count in the file: 8 `when others` keywords (3172, 4118, 5073, 6767, 8659, 8813, 8963, 9037) and 3 `when E : others` / `when F : others` handlers (8681, 8790, 8802). **Only 5 of the 8 keyword blocks are exception handlers**: 4118, 5073 and 8659 are `case ... when others =>` arms (no exception involved). The 3 qualified handlers are missing from the study list. Per block, the human decides (no choice proposed here).

| Line | Kind | Enclosing unit | What it catches (which calls can raise) | Handler action | Violation rows | Options for the human |
|---|---|---|---|---|---|---|
| 3172 | exception handler | Generate_Help_Core (3140-3178) | Build_Help_Document and Renderer.Render. Render calls application section renderers (comment 3140): user code can raise. | Free (Document), then `raise` (3173-3174). | none (3173-3174 not in the list) | keep as re-raise wrapper at the boundary + Xcov exemption; delete; merge with the other wrappers |
| 4118 | case arm `when others => null` | Visit_Redacted_Tokens (about 4000-4120), walk over AST node kinds | Nothing: it is an arm of a case on node kinds, not an exception. Not a catch-all. | null | none (4119 not in the list) | enumerate the node kinds, or keep the arm; no Xcov involved |
| 5073 | case arm `when others => null` | Bind_Node_Levels (about 5040-5075), node classification | Nothing: case arm, not an exception. | null | none (5074 not in the list) | same as 4118 |
| 6767 | exception handler | Write_Pending_Translator_Records (6754) | Framework writes only; the block calls no translator (P7d-2i, not re-read). | null (swallowed) | 6768 (U, F5a) | delete (the call must then be proved non-raising); keep with Xcov; wrapper |
| 8659 | case arm `when others` (study: "defect handler") | Run_Core, `case Exec_Result.Status` (8640-8668) | Nothing: the other Exec statuses (handler, hook, prerequisite errors). Functional branch, not a catch-all. | handler-error diagnostic, hook-rejection exit code | none (8660-8663 not in the list) | the study label is wrong: a case arm, not a defect handler (the defect handler is 8681). Options: keep as a functional arm; or name the remaining statuses |
| 8681 | `when E : others` (not in study list) | Run_Core (end about 8690) | Exceptions escaping Run_Core: framework defects only, user callbacks end at their Try boundary (Hooks Callback_Raised, 8548-8559). | internal-error with Exception_Identity_Text, then `raise` (8685-8686) | 8685, 8686 (U, F5a) | keep as re-raise wrapper + Xcov; delete (the internal error is then lost) |
| 8790 | `when E : others` (not in study list) | Run_With_Argv (8695-8968), around the Run_Core call (8788) | Exceptions escaping Run_Core (framework defects). Also runs the finalizer on the defect path (8800; the normal path is 8823). | save occurrence, Finalize_Run (Exit_Internal), write pending translator records, re-raise the original (8796-8820) | 8796, 8798, 8800, 8819, 8820 (U, F5a) | option: keep as re-raise wrapper + Xcov, or one shared wrapper with 8802/8813/8963/9037 |
| 8802 | `when F : others` (not in study list) | inside the 8790 handler, around Finalize_Run (8800) | Exceptions from Finalize_Run. User On_Finalize raises are caught in Execute_Hooks_At_Point (8734-8749): framework defects only. | internal-error "On_Finalize hook failed" (8811) | 8811 (U, F5a) | same as 8790 |
| 8813 | `when others` (study: "defect handler") | inside the 8802 handler, around the report emit (8808-8812) | An exception while building or emitting the report of a failed finalizer. | null: the report is dropped (8814) | 8814 (U, F5a) | option: keep (the report drop is intended), or delete (an exception from the report then escapes the 8802 handler) |
| 8963 | exception handler `when others` | Run_With_Argv outer block (8962-8967) | Any exception from the body of Run_With_Argv. | reset Run_In_Progress and translator run, `raise` (8964-8966) | 8964, 8965, 8966 (U, F5a) | option: keep as re-raise wrapper + Xcov, or one shared wrapper with 8790 |
| 9037 | exception handler `when others` | Run (9018), around Run_With_Argv (9035) | Any exception from Run_With_Argv. | restore Active_Stdout / Active_Stderr, `raise` (9038-9040) | 9038, 9039, 9040 (U, F5a) | keep as re-raise wrapper + Xcov; merge with the others |

Note on the options: Ada has no `finally`. Deleting a re-raising handler removes its cleanup (terminal restore, run flags, finalizer) unless the cleanup moves into a controlled type or the boundary is restructured. That is a fact for the choice, not a choice.

## 5. Study references used (no change proposed)

- Q7 scope (3 entry points) and the Q1 capacity decision are applied as written: F5d keeps the public Pre (Q1); the `Set_Options_Format_Config` raise (3470) is R with the Q7 Result lot P7e-8.
- The 26 defect-handler rows named by P7d (126-132, 146-152, 6768, 8685-8686, 8796-8820, 8964-8966, 9038-9040) are the 26 U F5a rows here.

## 6. Gaps against study section A.5 and the P7d inventory

1. **Count**: 404 non-exempted (406 XML minus the 2 exempted rows 4064/4065). The ratchet baseline for root_command is 430; HEAD has 404, so the gate shows no regression for this file.
2. **Lines moved since [inv]**: 3553 -> 3556, 3843 -> 3848, 3910 -> 3911 (now the second operand), 5819 -> 5828. Absent at HEAD: 8161 (P7d reopened row), 8598-8600 (topic leak, P7d U), 7911-7912 (version output). Closed or moved; not re-checked row by row.
3. **F5b**: study section A.5 lists about 13 rows. HEAD has 30 U rows (including the 4429 Current_Root condition and the completion and shortcut handle guards 2674, 2710, 2716-2717, 2797-2798, 2940-2941, 9241-9243, 9305-9307, 9503, 9508-9510). Study section B.4 F5b does not list them: they follow the same argument (Current_Root set at 7114; handles set at registration).
4. **F5c**: study says 8 rows; HEAD has 7 (2677 is a function header, not a row).
5. **F5d**: 12 rows, as the study says. The 6 builtin registration guards (3078, 9162, 9182, 9204, 10072, 10087) rely on BUILTIN_DECLARATIONS = 6; P7e-15a has to check that count.
6. **F5e**: the study list (1352, 1732, 1750, 1762, 1948, 1983, 2594, 3834, 3874, 3910, 4150, 4180, 4317, 4399, 4463, 4518, 5014, 5118, 5323, 5428, 5522, 5624, 5819, 8118, 9643, 9716, 9727, 9793 [inv]) mostly names function headers or stale lines. The HEAD rows of that area are resolved in section 3. Of the 32 F5e U rows, 9 were already U in the P7d-based classification, 23 come from section 3.
7. **F5f**: 1 row (2464), as the study says. Example_At keeps its Pre (Q11).
8. **F5g**: the study names 3546 and 3645 [inv]; HEAD has 9 U rows (3556, 3671, 3678, 3683, 3684, 7355, 7356, 7359, 7360). The Shape_Conflict block (7355-7360) is absent from section A.5.
9. **F5h**: 770 is R, not U: the study files it in section C with no sub-lot and no proof. The public path (empty translation of the hook message) is the case the study's Q4 rule (empty translation -> default, P7e-4b) fixes; the guard becomes dead only after that lot.
10. **F5i**: the study says 3470 is "covered by a test". At HEAD the raise is **not executed** (the statement is in the violation list), so no test reaches it.
11. **section B.5 `when others`**: wrong composition (section 4). The study calls 8659 a defect handler; it is a case arm. The defect handlers are the `when E : others` blocks 8681, 8790 and 8802, absent from the study.
12. **Sub-lots (definitive)**: every U row has its sub-lot in the row table. F5a -> P7e-15b; F5b, F5c, F5f, F5g -> P7e-14; F5d -> P7e-15a; F5e -> P7e-14 except 7881 and 7892 -> P7e-12 (the dead help-short guard, same area as D-h). The rows not listed in section E and now assigned: 2607, 3354, 6987, 7061, 7275, 8654, 8655 (P7e-14); 7881, 7892 (P7e-12); 723, 1736, 1955, 1986, 3874, 4152, 4184, 4187, 4295, 4308, 4401, 4465, 5014, 5118, 5323, 5428, 5624, 5828, 8118, 9643, 9716, 9727, 9793 (P7e-14). Section E should list them.
13. **D-h rows**: 3848 (x7), 3893 (x5), 4960-4995 (4), 7897, 7906 are R and close with the D-h tests (P7e-12). The study says those tests flip; the HEAD rows confirm the arms are not covered.
14. **Reopened P7d rows**: 7897 and 7906 remain open (D-h); 8581 is D-a (R). 8524 (closed by a P7d test) is absent from the HEAD violation list.
15. **Not re-verified in this pass**: the R notes of the 252 F5j rows and the D-x rows take the P7d classification (the brief allows a short note). The U rows of revision 1 were verified in the first pass; this pass verified the 27 revision-1 DECISION rows (section 3).
