# root_command.adb gnatcov inventory (P7d-2)

Source: libs/cli/src/aclida-cli-commands-root_command.adb (10104 lines), TSV /tmp/p7d/aclida-cli-commands-root_command.adb.tsv.
All dispositions below are PROPOSALS, to decide by the human. No Assume, no clamp, no defensive guard proposed.
Classification is from reading the code at each line; confidence is medium for groups marked (?). No test was run.

## 0. Row count
- 501 rows (251 STATEMENT, 163 DECISION, 87 CONDITION), not 499. I cannot explain the brief's 499.
- 473 distinct lines. 16 (line,kind,message) tuples repeat, 27 extra rows in all: they are separate conditions of one
  decision (the TSV has no condition column): 3843 x7, 3886 x5, 4097/4609/4849 x3, and 2 each at 269, 932, 1270, 1375,
  4041, 4429, 4963, 4989, 5691, 6500, 6673. They are not duplicates to drop.
- 3 rows sit in expression functions with no body header: 1187 Running_Builtins, 2668 No_Root_Error, 2677 No_Provider_Error.
- Result: REACHABLE 370, UNREACHABLE-by-design 131 (total 501).

## 1. Unreachable families (131 rows) and proposed dispositions (all: to decide by the human)
| Family | Rows | Lines | Why unreachable | Proposed SPARK-way disposition |
|---|---|---|---|---|
| Current_Root = null guards | 34 | 1187,1205-1206,1229-1230,2668,2710,2715-2717,2796-2798,2939-2941,3910,4064-4065,4182,4429(1),9241,9243,9245,9305-9307,9503,9508-9510,9622-9624 | Every user is reached only during Run, after Run_Core sets Current_Root (comment at 4054 says so). Handler Help_Command_Path_Arg / Shell_Arg / Install_Flag / Words_Arg are set when the builtin is registered. | Handlers/callbacks take the root from the run state (not-null access or a Pre Current_Root /= null that Run_Core proves); drop the guards and No_Root_Error. The existing Xcov exemption at 4057-4067 stops being needed. Note: rows 4064/4065 still appear in the TSV, so that exemption is not honoured. |
| Provider-null guards | 7 | 2677,2832-2834,2891-2893 | Current_Shortcut_Provider is set at 10057 before the handlers are attached. | Make it a not-null access (set once by Register_Builtin_Shortcut_Command); delete No_Provider_Error. |
| Max_Custom_Args capacity else-branches | 12 | 1655,1665,1676,1845,1856,1868,3078,9162,9182,9204,10072,10087 | Public Add_* already have Pre Has_Declaration_Capacity (ads 702,711,756,769); builtins fit in the BUILTIN_DECLARATIONS headroom of Max_Custom_Args (ads 2227). | Remove the `if Count < Max` guard; for the builtins, a ghost lemma/Pre that User_Count + builtins <= Max_Custom_Args. |
| Defect handlers (when others) and their text | 26 | 126-132,146-152,6768,8685-8686,8796-8820,8964-8966,9038-9040 | Handlers, hooks, validators, providers and translators are already caught at their own boundary (Try_*/callback outcome). Only a framework defect reaches these. Message_Of/Exception_Identity_Text are called only from them (8685, 8811). Write_Pending_Translator_Records handler (6766) cannot raise: it calls no translator. | Under the AoRTE claim these handlers disappear; delete them and Message_Of/Exception_Identity_Text. If the human keeps a last-resort re-raise, move it to a SPARK_Mode Off wrapper and exempt it there (Off boundary only, last resort). |
| Spelling/shape conflict re-check | 10 | 3553,3671,3677,3681,3684,3843(1: Depth>=1),7355-7357,7360 | Comment at 3667: registration already rejects it (Pre Has_Conflicting_Declaration, llr_8_parse.42). Conflict is therefore always empty. | Delete Spellings_Conflict use in Build_Option_Definitions, the Conflict out-parameter and the Shape_Conflict exit; carry the invariant "no conflicting declaration" in the registry. |
| Argument/index/range guards | 42 | see group table (G) | Callee Pre or a field type already excludes the case: Command_Id_Extended field never No_Command (1375,1955,5828), Argument_Access never null (1986,9643,9716,9727), index in range (4152,4184/4187,4308,4401,4465,4521,5323,5522,5624,7275,8118,9793), fallback after a loop proved by Pre (723 needs an Error in Diags, 2464 Example_At, 3354 Custom_Arg_Slot), registered-command guards (1736,1754,1770-1771), empty message (770, nonempty guaranteed by hook channel), unreachable topic leak (8598-8600, comment 8596), Raw_Argv empty (3874), Arguments'Length>0 (1270), Help_Def_Index stale (2607), Path_Len = 0 (5014), Num positional index (5118), Env var vanished (4338), Truncated (5428), Source_Label (n/a). | Per row: Pre on the caller-proved subprogram, narrower type (Custom_Arg_Entry.Command_Id : Command_Id, not Extended), loop restructure so the post-loop return is dead, delete the branch. Rows 1770/1771/1754/1736 (Has_Conflicting_Environment_Variable, public, no Pre on Command_Id) need Pre => Is_Registered_Command; until then a test could reach them. |

(G) Per-group split is in section 2 (column U with the family tag).

## 2. Groups (nearest enclosing subprogram; nested = Parent > Child). Cols: S/D/C rows, R reachable, U unreachable
Range = body lines. LLR quotes <= 20 words. "no LLR" = none found by grep of requirements/llr.

### 2a: lines 1-1170 (44 rows: R32 U12)
| Group (lines) | S | D | C | R | U | Verdict / LLR |
|---|---|---|---|---|---|---|
| Message_Of (125-133) | 5 | 0 | 0 | 0 | 5 | U defect: only caller is Exception_Identity_Text |
| Exception_Identity_Text (145-153) | 5 | 0 | 0 | 0 | 5 | U defect: callers 8685 (defect handler), 8811 (failing finalizer) |
| Record_Translator_Failure (228) | 0 | 1 | 0 | 1 | 0 | R: translator raises with empty message. llr_7_exit_codes.20 "When a translation callback raises during a run, the framework shall record the failure as a callback-error" |
| Decide (240) | 0 | 0 | 1 | 1 | 0 | R: two failures, lower number wins. llr_7_exit_codes.20; llr_20_shell.56 "...earlier failure already fixed the exit code, keep..." |
| Lowest_Error_Number (262) | 0 | 0 | 2 | 2 | 0 | R: diag list with warning before error. llr_15_diagnostics.11 (usage error exit code) |
| Lowest_Translator_Record (280) | 0 | 1 | 0 | 1 | 0 | R: translator record + non-translator report. llr_7_exit_codes.20, llr_16_i18n.10 |
| Validator_Raised_Text (369) | 1 | 1 | 0 | 2 | 0 | R: validator raises with empty message. llr_9_val.33 "catch, at the validator dispatch boundary, any exception that escapes a user validator" |
| Bind_Shortcuts (458) | 2 | 2 | 1 | 5 | 0 | R: empty argv, first token "--", Name/Lookup raising. llr_20_shell.58 (public Bind_Shortcuts, provider raises), llr_20_shell.55, llr_20_shell.23 |
| Field_Loc (666) | 0 | 0 | 1 | 1 | 0 | R (?): Value_Loc.Arg=0 (value from env/default) or empty span. no LLR (FUNC-PARSE-015 only) |
| Failure_Exit_Code (710) | 1 | 1 | 0 | 1 | 1 | R 718: warning precedes error. U 723: fallback return after the loop (caller always has an error): Pre Has_Errors (Diags) |
| Late_Failure_Exit_Code (733) | 2 | 2 | 0 | 4 | 0 | R: earlier error with explicit code (callback-error). llr_20_shell.56, llr_9_val.33 |
| Emit_Hook_Rejection (768) | 0 | 1 | 0 | 0 | 1 | U: Length(Error_Msg)=0 never occurs (comment 763); Pre Length > 0 |
| Set_Category_Priority (827) | 3 | 1 | 0 | 4 | 0 | R: set the same category twice. llr_12_help.11 "optional descriptions for command categories", llr_1_cmd.3 |
| Visible_Option_Names (912) + Add | 0+0 | 2+0 | 0+3 | 5 | 0 | R: hidden option, inherited vs same level, duplicate name. llr_9_val.5 "suggest the closest valid names", llr_15_diagnostics.8, llr_8_parse.14 |
| Add_Suggestions (953) | 2 | 0 | 0 | 2 | 0 | R: several option/value candidates. llr_15_diagnostics.8 "express a did-you-mean suggestion as a help line" |
| Has_Positional_Arguments (1097) | 0 | 0 | 1 | 1 | 0 | R: owner match but option, not positional. llr_12_help.30 (hybrid/direct, visible sub-command word) |
| Create_Help_Flag_Fallback (1140), Create_Version_Flag_Long_Only (1153) | 2 | 0 | 0 | 2 | 0 | R: user owns -h / -V. llr_1_cmd.15 "deferred flag registration to resolve conflicts between built-in flags and user-defined flags" |

### 2b: lines 1171-2820 (57 rows: R25 U32)
| Group | S | D | C | R | U | Verdict / LLR |
|---|---|---|---|---|---|---|
| Running_Builtins (1187) | 0 | 1 | 0 | 0 | 1 | U: Current_Root null |
| Lookup_Argument_By_Long_Name (1203) | 1 | 1 | 0 | 0 | 2 | U: null root (completion runs inside Run) |
| Lookup_Positional (1225) | 1 | 3 | 0 | 2 | 2 | R 1241 FALSE, 1248 variadic last: llr_20_shell.25 "resolve the completion context for a command chain", llr_20_shell.28. U 1229-1230 null root |
| Should_Early_Exit (1255) | 0 | 0 | 2 | 0 | 2 | U (?): Arguments'Length > 0 (caller guard 3874); Pre Arguments'Length > 0 |
| Rel_Is_Argument_Present (1320) | 0 | 0 | 1 | 1 | 0 | R: unset argument in a rule. llr_9_val.4 "treat an argument as present only when the command line, the env..." |
| Rel_Get_Argument_Value (1334) | 3 | 0 | 0 | 3 | 0 | R: value-role typed rule reads the value. llr_9_val.3, llr_9_val.4 |
| Has_Visible_Short_Name (1352) | 0 | 0 | 2 | 0 | 2 | U: Owner /= No_Command (field type) |
| Get_Engine (1534) | 1 | 0 | 0 | 1 | 0 | R: call it. no LLR |
| Add_Argument/Flag/Option (1653,1663,1674,1843,1854,1866) | 0 | 6 | 0 | 0 | 6 | U capacity |
| Is_Strict_Ancestor (1732), Is_Env_Entity_In_Scope (1750), Has_Conflicting_Environment_Variable (1762) | 1 | 2 | 2 | 0 | 4 | U: Pre Is_Registered_Command (see section 1) |
| Is_Visible_Argument (1948), Any_Unreachable (1983) | 0 | 0 | 2 | 0 | 2 | U: Owner/null guards |
| Add_Subcommand with Handler (2038) | 0 | 1 | 0 | 1 | 0 | R: null handler. no LLR |
| Add_Exit_Code root (2353) and by Id (2367) | 5 | 1 | 0 | 6 | 0 | R: declare a code, status Declared and not. llr_7_exit_codes.1 "allow applications to declare named exit codes with per-command descriptions" |
| Example_At (2445) | 1 | 0 | 0 | 0 | 1 | U: `raise Program_Error` after the loop; Pre Position <= Example_Count; make the post-loop dead |
| Set_Man_Title (2512), Set_Man_Source (2517) | 2 | 0 | 0 | 2 | 0 | R: call them. llr_14_doc_facts.2 "let an application declare the defaults of the man-page header on the root command" |
| Add_Builtin_Help_Arg_Recursive (2594) | 0 | 0 | 1 | 0 | 1 | U (?): Help_Index > Option_Length stale index; invariant |
| No_Root_Error (2668), No_Provider_Error (2677) | 2 | 0 | 0 | 0 | 2 | U: see guards |
| Shortcut_Usage_Error (2686), Shortcut_Failure (2700) | 6 | 0 | 0 | 6 | 0 | R: `shortcut add x`, provider Add fails. llr_20_shell.22 (built-in shortcut command) |
| Handle_Help (2707) | 2 | 3 | 0 | 1 | 4 | R 2740: empty word `app help ""`. llr_8_parse.52 "When the built-in help flag ... appears ... print the help of ...". U: 2710, 2715-2717 |
| Handle_Version (2794) | 3 | 2 | 0 | 2 | 3 | R 2805/2809: no version set. llr_1_cmd.14 (version subcommand). U 2796-2798 |

### 2c: 2821-2934 Handle_Shortcut_Add/Remove (33 rows: R27 U6)
Handle_Shortcut_Add (2821, 18 S): R15 (Count<2, add OK, provider Add failure), U3 (2832-2834 provider null).
Handle_Shortcut_Remove (2883, 15 S): R12 (Count=0, remove OK/failure), U3 (2891-2893).
LLR: llr_20_shell.22 "provides a Register_Builtin_Shortcut_Command primitive ... attaches a built-in" ; llr_20_shell.19.
Test: run `app shortcut add`, `add t x y`, `remove`, `remove t` with a Static_Shortcut_Provider and a failing provider.

### 2d: 2936-3033 Handle_Shortcut_List (46 S: R43 U3)
R: list with 0/1/2+ providers (Show_Suffix), unsorted entries (insertion sort), multi-token expansion, provider Try_List/Try_Name raising (test double raising; user-callback raise is reachable by a test, no exemption needed), Row_Count >= Max_Rows (1024 entries: reachable but flag to the human: design out with a vector, AoRTE).
U3: 2939-2941 null root. LLR: llr_20_shell.22, llr_20_shell.57 "When a value or shortcut provider raises an exception during a Run, record the callback-error outcome".

### 2e: 3039-3960 (36 rows: R26 U10)
| Group | S | D | C | R | U | Verdict / LLR |
|---|---|---|---|---|---|---|
| Add_Builtin_Help_Subcommand > Example (3039) | 0 | 1 | 0 | 0 | 1 | U capacity |
| Get_Path_String (3124) | 1 | 0 | 0 | 1 | 0 | R: call the Context overload. no LLR |
| Custom_Arg_Slot (3332) | 1 | 0 | 0 | 0 | 1 | U: return after loop under Pre; restructure |
| "=" Options_Format_Config (3374) | 1 | 1 | 0 | 2 | 0 | R: compare unequal configs. no LLR (FUNC-HELP-004) |
| Is_Valid_Options_Format_Config (3418) | 4 | 4 | 0 | 8 | 0 | R: Length>16, Length=0, description-left, no left id. no LLR. Design option: subtype Length range 0..16 would make 3423-3424 U |
| Set_Options_Format_Config (3467) | 1 | 1 | 0 | 2 | 0 | R: invalid config raises Assertion_Error. no LLR |
| Spellings_Conflict (3546) / Build_Option_Definitions (3645) | 2 | 3 | 0 | 0 | 5 | U conflict re-check |
| Classify_Levels (3761) | 0 | 2 | 0 | 2 | 0 | R: path at Max_Path_Depth; topic leaf with trailing word. llr_13_help_topics.1, llr_8_parse.25 |
| Builtin_Shadowed (3834) | 0 | 0 | 7 | 6 | 1 | R: sub-command option shadows --help/--version/-h/-V at its level. llr_1_cmd.15. U: Depth >= 1 |
| Process_Early_Exit (3857) | 0 | 0 | 7 | 5 | 2 | R 3886 x5: Level 0 vs >0 tokens with --version. llr_1_cmd.10. U: 3874 Raw_Argv empty, 3910 null root |

### 2f: 4017-4522 (38 rows: R24 U14)
| Group | S | D | C | R | U | Verdict / LLR |
|---|---|---|---|---|---|---|
| Visit_Redacted_Tokens (+ Scope_Declares_Sensitive_Positional) (4017) | 1 | 3 | 5 | 6 | 3 | R: sensitive option without token (env/default), option with value, inherited sensitive positional. llr_15_diagnostics.14 "When an argument is marked sensitive, ... render any command-line excerpt with a fixed marker". U 4064-4065 null root, 4107 positional without loc (?) |
| Register_Sensitive_Tokens > Register (4150) | 0 | 1 | 0 | 0 | 1 | U: Token < Argv length (index from argv) |
| Help_Word_Loc (4180) | 1 | 2 | 0 | 0 | 3 | U: J>0 and Index in range always |
| Sensitive_Source_Label (4208) | 0 | 0 | 1 | 1 | 0 | R: sensitive env value. llr_17_env.23 "omit its raw value from every error" |
| Add_Source_Note (4226) | 2 | 1 | 1 | 4 | 0 | R: value from env/provider/default, with/without name. llr_15_diagnostics (FUNC-DIAG-005), llr_20_shell.12 |
| Point_At_Argument (4285) | 2 | 2 | 1 | 3 | 2 | R: flag without value, secondary span. llr_15_diagnostics.7. U: 4295 (J <= Count), 4308 -> Pre J <= Count |
| Env_Value_Error (4317) | 0 | 1 | 0 | 0 | 1 | U (?): Env_Exists false after a value was read |
| Loc_Text (4399) | 0 | 1 | 0 | 0 | 1 | U: Loc.Arg+1 in argv by construction; Pre |
| Typed_Name x2 (4416,4427) | 0 | 1 | 3 | 3 | 1 | R: short spelling with long name, positional skip. llr_15_diagnostics.8. U: 4429 null root |
| Typed_Name_Of (4447) | 0 | 1 | 0 | 1 | 0 | R: option located by value only. no LLR |
| Arity_Error (4463) | 0 | 1 | 0 | 0 | 1 | U: arg always registered; Pre |
| Last_Token_Of (4482), Point_At_Word (4496) | 2 | 4 | 0 | 6 | 0 | R: argument with no location (env/default). llr_8_parse.29 (arity), llr_15_diagnostics.7 |
| Rel_Conversion_Failed (4518) | 0 | 0 | 1 | 0 | 1 | U (?): J=0 never (callback arg registered) |

### 2g: 4531-4900 Constraint_Diagnostic (27 rows: R27 U0; S4 D13 C10)
R: typed relationship diagnostics: any-of / all-of / forbidden / conditions / value role / message and note overrides.
Not every branch verified; some shapes (4571 Condition null, 4575 Effect null) depend on the typed-rule constructors: confirm per shape.
LLR: llr_9_val.3 "validate declared option and argument relationships before the command handler runs, supporting mutually exclusive..."; llr_15_diagnostics.7 "one span per involved argument that has a token"; llr_9_val.4.

### 2h: 4901-5810 (32 rows: R26 U6)
| Group | S | D | C | R | U | Verdict / LLR |
|---|---|---|---|---|---|---|
| Node_Bare_Name (4916) | 3 | 1 | 0 | 4 | 0 | R: `--no-x` negated long flag. llr_8_parse (flag negation); no exact LLR |
| Bind_Node_Levels (+Is_Builtin, Bind_Target) (4940) | 3 | 2 | 8 | 12 | 1 | R: user flag named help/version/short builtin, negation suppressed, out-of-scope first token. llr_8_parse.41 "report an out-of-scope occurrence with the precedence of a genuinely unknown option". U 5014 (Path_Len=0) |
| Sync_AST_To_Handles (5084) + Bind_One_Value, Bind_Option_Value | 1+0+0 | 5+1+1 | 1+0+1 | 5 | 5 | R: validator raised (5588-5589), flag present, repeated occurrence, empty context overflow. llr_9_val.33, llr_8_parse.29. U: 5118, 5522, 5624 (occurrence log capacity: bound by design), 5323, 5428 |
| Bind_Env_Entities (5679) | 1 | 2 | 2 | 5 | 0 | R: env entity out of scope, invalid value, not stored. llr_17_env.15 "When an invalid value read from an option-bound environment variable is reported, emit a diagnostic..."; llr_18_env_prefix_binding.1 |

### 2i: 5811-6790 (23 rows: R21 U2)
Build_Declared_Path (5819) C1 U: `Current /= No_Command` never false (root reached first). Bind_Source_Elements (5907) 6 R: arity error from provider/env with Source note. Bind_Config_Providers (6031) 6 R: provider raising at each call (6119,6139,6154,6162,6164) and Resolved-or-Raised; llr_20_shell.13 "When a provider returns the Failed state for an argument, ... not abort the parse"; llr_20_shell.57. Apply_Defaults > Apply (6322) 2 R: validator raised on default; llr_9_val.33. Build_Unexpected_Argument (6467) 3 R: Collector mode, llr_15_diagnostics.13. Has_Application_Subcommand (6665) 2 R: llr_12_help.30. Take_Reported_Diagnostics (6690) 1 R (?): pending point for a handle not registered in this root (a foreign handle; or Pre it). Write_Pending_Translator_Records (6754) 1 R (reported non-translator diag) + 1 U (handler 6768, defect).

### 2j: 6791-7700 (36 rows: R31 U5)
Builtin_Request_Exit (6800) 2 R: warnings before help/version. Run_Core > Fire_Error_Hooks (6974) 3 R (hook raised; unresolved command id). > Add_Shortcut_Note (7012) 2 R: shortcut expanded then a parse error. > Emit_Unknown_Option (7036) 4 R: short unknown option, `-x` suggestion, owner found. llr_9_val.5; llr_15_diagnostics.8. Run_Core up to 7700: R20 U5: On_Initialize hook raises/rejects (7232-7235), shortcut lookup raised/Failed (7283-7290, 7345-7349), mode check, collector mode unknown params, hook at 7689-7695. llr_3_hooks.14; llr_3_hooks.7 "application-level On_Initialize hooks"; llr_20_shell.55/.56. U: 7275 (Level_Of range), 7355-7357, 7360 (Shape_Conflict).

### 2k: 7701-8690 (41 rows: R35 U6)
Run_Core remainder: collector flags 7761-7799, help/version short-name suppression 7881-7912 (llr_1_cmd.10, llr_1_cmd.15), has-errors late failure 7973-7980, deprecated command/option 8131-8180 (llr_15_diagnostics.12 "When the command line uses a deprecated command on the resolved path or a deprecated option occurrence, print..."), validation-failure and post-hook raise 8475-8505 (llr_3_hooks.2, llr_9_val.33), prerequisite raised 8654-8655 (llr_1_cmd.32 "When a prerequisite predicate raises, the execution machine skips ... pre-handler hooks and the handler"). U: 8118 Token_Text range, 8598-8600 topic leak, 8685-8686 defect handler (counted in defects).

### 2l: 8691-9234 (35 rows: R19 U16)
Run_With_Argv (8695, 25 rows): R15: nested Run 8761-8762 (llr_1_cmd.18 "reject a nested Run"), translator-record exit 8842 (llr_7_exit_codes.20, llr_39_nfr.11), stdout/stderr write or buffered-loss paths 8868-8956 via a failing terminal test double (llr_39_nfr.8, llr_39_nfr.9, llr_39_nfr.11); U10: defect handlers 8796-8820, 8964-8966. Run (8973) 3 R: nested, and 8985 needs process argv > 0 (run the test exe with arguments or bbt). Run (9018) 3 U: handler 9038-9040. Has_Completion (9100) 1 R: call it. Add_Builtin_Completion_Subcommand > Example (9105) 3 U capacity.

### 2m: 9235-9610 (36 rows: R26 U10)
Handle_Completion (9235) R21 U6: unrecognised shell, unsupported version, script generation, no backend selected, undeterminable install path (llr_20_shell.31 "built-in completion subcommand ... generates shell completion scripts", llr_20_shell.45 "invoked without a shell positional and detection recognises no registered backend"). Write_And_Report (9269) 1 R: existing file. U: 9241, 9243, 9245, 9305-9307. Handle_Complete (9499) R4 (Arg_Count = 0, Selected null; llr_20_shell.28), U4 (9503, 9508-9510).

### 2n: 9611-10104 (17 rows: R8 U9)
Handle_Dump_Registry (9617) + Mark: R3 (9637 Dump_Id absent, 9657/9670 Version/Help flag absent; llr_21_command_ir_json_dump.11, llr_20_shell.60), U7 (9622-9624 null root, 9643/9716/9727/9793 null/No_Command guards). Register_Shortcut_Provider (9898) 5 R: alias vs token, existing provider Name/List raising, existing token (llr_20_shell.19, llr_20_shell.59 "provider raises while Register_Shortcut_Provider reads the tokens"). Register_Builtin_Shortcut_Command (10034) 2 U capacity.

## 3. Proposed sub-lots (reachable counts add to 370; U to 131)
| Sub-lot | Lines | Subprograms | R | U | LLRs to target |
|---|---|---|---|---|---|
| P7d-2a | 1-1170 | Message_Of .. Create_Version_Flag_Long_Only | 32 | 12 | llr_7_exit_codes.20, llr_9_val.33, llr_20_shell.55/.56/.58, llr_15_diagnostics.8/.11, llr_12_help.30/.11, llr_1_cmd.15 |
| P7d-2b | 1171-2820 | Lookup_*, Rel_*, Add_*, Add_Exit_Code, Man_*, Shortcut_*_Error, Handle_Help, Handle_Version | 25 | 32 | llr_9_val.3/.4, llr_7_exit_codes.1, llr_14_doc_facts.2, llr_20_shell.25/.28, llr_8_parse.52, llr_1_cmd.14 |
| P7d-2c | 2821-2935 | Handle_Shortcut_Add, _Remove | 27 | 6 | llr_20_shell.22, .19 |
| P7d-2d | 2936-3038 | Handle_Shortcut_List | 43 | 3 | llr_20_shell.22, .57 (one list test family, one handler) |
| P7d-2e | 3039-3960 | Get_Path_String .. Process_Early_Exit | 26 | 10 | llr_1_cmd.15/.10, llr_13_help_topics.1, llr_8_parse.25; options-format: no LLR |
| P7d-2f | 4000-4530 | Visit_Redacted_Tokens .. Rel_Conversion_Failed | 24 | 14 | llr_15_diagnostics.14/.7/.8, llr_17_env.23, llr_20_shell.12 |
| P7d-2g | 4531-4900 | Constraint_Diagnostic | 27 | 0 | llr_9_val.3/.4, llr_15_diagnostics.7 |
| P7d-2h | 4901-5810 | Node_Bare_Name .. Bind_Env_Entities | 26 | 6 | llr_8_parse.41/.29, llr_9_val.33, llr_17_env.15, llr_18_env_prefix_binding.1 |
| P7d-2i | 5811-6790 | Build_Declared_Path .. Write_Pending_Translator_Records | 21 | 2 | llr_20_shell.13/.57, llr_9_val.33, llr_15_diagnostics.13, llr_12_help.30 |
| P7d-2j | 6791-7700 | Builtin_Request_Exit, nested helpers, Run_Core first half | 31 | 5 | llr_3_hooks.14/.7, llr_20_shell.55/.56, llr_9_val.5, llr_15_diagnostics.8 |
| P7d-2k | 7701-8690 | Run_Core second half | 35 | 6 | llr_1_cmd.10/.15/.32, llr_15_diagnostics.12/.13, llr_3_hooks.2 |
| P7d-2l | 8691-9234 | Run_With_Argv, Run x2, Has_Completion, Add_Builtin_Completion_Subcommand | 19 | 16 | llr_1_cmd.18, llr_39_nfr.8/.9/.11, llr_7_exit_codes.20 |
| P7d-2m | 9235-9610 | Handle_Completion, Handle_Complete | 26 | 10 | llr_20_shell.31/.45/.46/.28 |
| P7d-2n | 9611-10104 | Handle_Dump_Registry, Register_Shortcut_Provider, Register_Builtin_Shortcut_Command | 8 | 9 | llr_21_command_ir_json_dump.11, llr_20_shell.60/.19/.59 |
2c and 2d could merge (R70) if one test family covers both; 2n could merge with 2m (R34). 2d is the largest single-handler lot.

## 4. Caveats
- R counts include MC/DC rows whose independence pair needs a specific input shape; each lot's author must confirm by a gnatcov report, not by my reading.
- Rows marked (?) are medium confidence. Moving a row between R and U changes only the lot's mix, not the line ranges.
- Run_Core is split at line 7700 (a cut inside the subprogram, by row line, not by nested body).
- Defect-handler rows (26) and Handle_Help/_Version null-root rows depend on one human decision each: delete under AoRTE, or exempt at a SPARK_Mode Off boundary.

## P7d-2j result (2026-11-23)

Scope: region 2j, lines 6791-7700 (Builtin_Request_Exit, nested helpers, first half of Run_Core).
Start state: HEAD fec752c1, 13 open rows of 36 (raw total 469).
Final state: 13 open rows of 36 (raw total 469; checker 467). Closed in 2j: 23 of 36.

### Commit audit and changes (tests and LLRs)
- `Test_Shortcut_Failed_Then_Raise_Keeps_Usage_Code`: `llr_20_shell.55` removed from its tags (the test asserts the `.56` case). `.55` has its own exit-3 test in `aclida_value_providers_tests`. Now also asserts the text `the shortcut provider raised the exception '`.
- `Test_Shortcut_Expansion_Named_On_Parse_Error`: restored from fec752c1, tagged `llr_20_shell.23`, asserts exit 2 and the exact note `the command line comes from the shortcut 't' provided by app.static`. The LLR was aligned to that note (human decision D1, `llr_20_shell.yaml` item 23, `meta.decision`): the content is required, not the English phrase `expanded from shortcut`, so the wording stays translatable.
- `Test_Hook_Warning_Printed_With_Help`, `Test_Hook_Warning_And_Error_Before_Help_Subcommand`: retagged `llr_15_diagnostics.9` (handler/validator handle diagnostics, wrong) to `llr_7_exit_codes.19` (help request: earlier diagnostics written in order, first recorded error decides, hook-reported errors count).
- `Test_Unknown_Short_Option_Beside_Registered_Option`: `llr_1_cmd.16` to `llr_8_parse.40` (criterion 3 of `llr_1_cmd.16` is the long spelling).
- `Test_Unknown_Bundled_Short_Option_Exits_Usage`: weak `unknown option` replaced by exact `unknown option '-x'` (the lexer emits one short token per character).
- `Test_On_Parse_Error_Raise_Is_Reported`: tagged `llr_3_hooks.18` and `llr_1_cmd.22`. Asserts exit 2 (the parse error is recorded first), `unknown option '--bogus'`, and `raised the exception 'PROGRAM_ERROR': hook boom` (callback-error report). Human decision D2 (`llr_3_hooks.yaml` item 18 text and `meta.decision`): a raised hook is exit 3 only when the run has not already failed; otherwise the first failure keeps its status and the raise is still reported on stderr.

### Open rows after the lot (13 raw, same as at the start)
Unreachable (skip; design-out candidates):
- 6987 `Fire_Error_Hooks`, `Path_Length > 0` conjunct. Inventory said R; it is U: `Command_Id /= No_Command` implies a non-empty path (`Path_Leaf` has `Pre Path_Length > 0`, the only caller passes `Resolution.Path`). Design out: Pre or drop the conjunct.
- 7061 `Emit_Unknown_Option`, `Length (Name) = 1` (short path). Inventory said R; it is U: the lexer emits one token per short character, so the length test is always true. Design out with a Pre.
- 7275 `Level_Of` else-branch: an argv token's `Loc.Arg` is always in `Levels'Range` (inventory U).
- 7355, 7356, 7359, 7360 `Shape_Conflict` block: registration already rejects it (inventory U; 7359 is the same block).

NO LLR (reachable; no test-verified LLR states the branch; no test written):
- 6859 binding list holding a warning next to an error (`Diag.Severity = Error` false): `llr_9_val.16` says warnings are non-blocking, not that they are rendered.
- 7345, 7346, 7350 shortcut provider `Failed` without a raise: `llr_20_shell.13` (the Failed-provider statement) is review-only; `llr_20_shell.56` needs a raise.
- 7548 `Mode_Topic` branch of the unknown-command check. Not U, although the first fix-round brief said so: the root can be put in topic mode with the public `Root.Set_Mode (App, Mode_Topic)`, and Step 6.2 skips the root (`Topic_Id /= Root_Id`, root_command.adb:7510), so the root reaches the `case` at 7547. No test-verified LLR states root topic-mode behaviour (`llr_13_help_topics.4` is review-only).
- 7580 empty or dash-leading first word after a command with subcommands: no test-verified LLR.

### Tests added
One test added: `Test_Shortcut_Expansion_Note_Is_Translated` (llr_20_shell.23). It runs the expansion with a French translator on the seam and checks the translated note names the token and the provider. It closes no new row (same code path as the English test).

### Fix round 1 (Terra r1, 2026-11-23)
- F1, `llr_1_cmd.16` criterion 3: the `--bogus` test asserts stdout empty and stderr exactly the ADR-0030 diagnostic with its excerpt (`error: unknown option '--bogus'`, `  |`, `  | app --bogus`, `  |     ^^^^^^^`). The short and bundled-short tests (`llr_8_parse.40`) assert stdout and stderr exactly too.
- F2, `llr_20_shell.23` translated note: the new test uses a translator on the seam for the note and the unknown-option message, and asserts the translated text with token and provider; the English note must be absent.
- F3, row 7548: reclassified NO LLR, not U (see the NO LLR list): root topic mode is reachable through `Root.Set_Mode`.
- F4: `Shortcut_Raising.Mode` is restored to `Lookup_Fails` on both paths; the token `t` in `Shortcut_Static` is forgotten before and after each use (`Forget_Expansion_Token`, both paths).
- Adversarial pass over the 2j tests:
  - `Test_On_Parse_Error_Raise_Is_Reported`: `llr_1_cmd.22` removed from its tags; that LLR is about middleware raises, not hook raises. `llr_3_hooks.18` alone.
  - `Test_Subcommand_On_Initialize_*` (`llr_3_hooks.9`): added the run without the subcommand, the subcommand hook must not run (`hook boom` / `hook rejection check` absent).
  - `Test_On_Initialize_Raise_Exits_Internal` (`llr_3_hooks.7`, `.9`, `.18`): added the run with an invalid command line, exit 3 and `hook boom`.
  - `Test_Hook_Warning_And_Error_Before_Help_Subcommand` (`llr_7_exit_codes.19`): asserts the warning is written before the hook error.
  - Finding, not fixed (code/LLR mismatch): `Test_Hook_Warning_Printed_With_Help` (`help nonexistent`) prints the unknown-target error before the hook warning. `llr_7_exit_codes.19` says diagnostics are written in the order they were recorded (the warning is recorded first). The order is therefore not asserted; the comment in the test says so. Human decision needed.
  - Item-level tags `llr_8_parse.40`, `llr_8_parse.41`, `llr_3_hooks.9`, `llr_3_hooks.18` and `llr_20_shell.23` cover more clauses than the 2j tests assert; sibling suites carry the rest (`aclida_level_classification_tests`, `aclida_option_level_binding_tests`, `aclida_shortcuts_tests`, `aclida_cli_hooks_tests`).

### execution_machine.ads 116 (not caused by this lot)
`aclida-cli-execution_machine.ads` 116 (`Failure_Frozen`: `Has_Failure and then (In_Hook or else Frozen)`), 241 and 243 are open at fec752c1 as well: measured in a temporary worktree at fec752c1, the checker gives `execution_machine.ads: 0 -> 3` and root_command 467 (raw 469), identical to HEAD. The inventory's "REACHABLE, closed" for 116 was statement-level; the open item is the MC/DC pair of the `or else` condition (`llr_1_cmd.34`, `Test_Failure_Predicates_Truth_Table`). Not closed by this lot; a test-verified MC/DC pair for `In_Hook` and `Frozen` is needed.

### Gates (final state, bda49c8f)
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`) | RC 0; 2775 run, 0 failed |
| `run-all-backends.sh vss` | `ok vss` |
| `gmake all-coverage` | no make error |
| `gmake check-coverage` | RC 2 (red): `root_command.adb: 430 -> 467` (within the ≤ 469 target; raw 469); `execution_machine.adb: 0 -> 3`, `execution_machine.ads: 0 -> 3` (same at fec752c1) |
| `gmake validate-reqs` | RC 0; regenerated `docs/requirements-migration-map.md`, committed |
| `gmake trace-check` | RC 0; 0 errors |
| `git status` | clean |

Earlier gate at f633dc15 (expansion test deleted): `uxstring wide_wide_string vss` all `ok`, not re-run for the final state beyond vss.

## P7d-2k result (2026-11-23)

Scope: region 2k, lines 7701-8690 (second half of `Run_Core`). Tests only: new suite `aclida_run_core_tests` (11 routines after fix round 4), public `Root_Command.Run` path with captured sinks, no internal mirror.
Start state (HEAD ec454841): 39 violation messages in the region in `reports/coverage/xml/aclida-cli-commands-root_command.adb.xml` (inventory: 41 rows, R35 U6). Checker `root_command`: 467 (raw 469).
End state (HEAD after 1062e557, with the P7d-2j fix round 1 on top): 17 messages open in the region, 22 closed. Checker `root_command`: 445 (raw 447). Baseline ratchet 430 is still exceeded, as before this lot. `execution_machine` .adb/.ads unchanged at 3/3 (outside this lot).
The row count differs (41 TSV rows vs 39 XML messages); I did not reconcile it, the XML message list is what the gate counts.

### Commits
- `b5df3a69` deprecated command and option warnings; raised or rejected validation and post-parse hooks; built-in `-V` vs user `-V` (also registers the suite in `aclida_cli_tests.adb`)
- `97d37a61` Collector mode: undeclared option and out-of-scope flag
- `ec3b57c0` translator failure after a handler-chosen exit code keeps the code
- `1062e557` drop three handler-skipped claims that no tagged LLR states
- `71b562f9` fix round 1 (Terra r1): built-in `-V` test dropped, `--version` output removed from the user `-V` test; exact callback-error lines; reported error after a chosen exit (same code); topic with no handler (llr_13_help_topics.9); stderr and stdout claims that no tagged LLR states removed
- `35ef5452` fix round 2: root topic without handler; same-code finalizer test dropped
- `2241fcba` fix round 3: post-parse hook tests dropped (D-b); suite documentation aligned
- fix round 4 (Terra r4): `Test_Deprecated_Option_Not_Given_Is_Silent` dropped (row 8161 reopened, NO LLR); the root-topic test builds its root without a handler (see row 8524); Collector label PARSE-027 (legacy id of llr_8_parse.40)

### Closed rows (22 measured at the first round; 7973 and 7980 reopened in fix round 3; 8161 reopened in fix round 4; 8524 added in fix round 2, not re-measured)
| Lines | Behaviour | LLR (verification: test) | Test |
|---|---|---|---|
| 7761, 7792, 7797-7799 | Collector collects an undeclared option; out-of-scope flag | llr_8_parse.40 | `Test_Collector_Collects_Undeclared_Long_Option`, `Test_Collector_Collects_Out_Of_Scope_Flag` |
| 8131, 8133-8134, 8145, 8147-8151 | deprecated command on the path: warning, span, note | llr_15_diagnostics.12 | `Test_Deprecated_Command_Warns`, `..._Without_Message` |
| 8180 | deprecated option used, no message (no note) | llr_15_diagnostics.12 | `Test_Deprecated_Option_Without_Message` |
| 8477-8478 | On_Validation_Failure raise, usage code kept | llr_3_hooks.18 | `Test_Validation_Failure_Hook_Raise_Keeps_Usage_Code` |
| 8503-8505 | On_Validation_Success raise, exit 3 | llr_3_hooks.18 | `Test_Validation_Success_Hook_Raise_Exits_3` |
| 8524 (SCO #7000, by analysis; not re-measured) | root in `Mode_Topic`, no handler: not an error | llr_13_help_topics.9 | `Test_Root_Topic_Without_Handler_Is_Not_An_Error` |

### Open rows: unreachable (skip)
- 8118 `Token_Text` range FALSE; 8598-8600 topic leak; 8685-8686 defect handler. Inventory U, confirmed.
- 7881 `Builtin_Help_Short_Name /= 0` FALSE and 7892 `Length (Resolved_Help_Short_Str) > 0` (MC/DC, no pair). `Builtin_Help_Short_Name` (root_command.adb:1592) returns only `'?'` or `'h'`, never `Character'Val (0)`, so both are dead. Not in the inventory's U list: misclassification. Design out the `Resolved_Help_Short_Str` conditional.
- 8654-8655 `if not Exec_Result.Callback_Raised` TRUE and the `Callback_Error_Diagnostic` call. Inventory said R (llr_1_cmd.32). Dead: `Exec_Callback_Error` is built only in `Raised_Callback_Result` (aclida-cli-execution.adb:264-289), which always sets `Callback_Raised => True`; the other producers (319, 526, 565, 619) go through it. Misclassification. Design out.

### Open rows: reachable, no test-verified LLR (NO LLR, no test written)
- 7911, 7912: version output on the Run_Core path. Human decision (Terra r1 fix round): version output has no LLR yet; a `--version` output LLR will be written in a later lot, and version requests are root-only. Unbundled `--version` and `-V` are answered before lexing (`Should_Early_Exit`), so these rows run only for bundled short spellings (e.g. `-vV`), which llr_8_parse.21 (review-only) states.
- 7897 (`Version_Wanted` MC/DC, short-spelling operand) and 7906 (version request on a sub-command): same bundled path; 7906 also needs a sub-command version request, which no LLR states.
- 8161 (`not Run_Locations (J).Is_Empty` FALSE: a deprecated option declared but not given). Reopened in fix round 4 (Terra r4, P2): llr_15_diagnostics.12 states the warning only WHEN a deprecated option occurrence is used; "not given, no warning" is the unstated converse. `Test_Deprecated_Option_Not_Given_Is_Silent` was deleted (no coverage-only test, human rule).
- 8165 FALSE (`First.Word.Arg = 0`): reached only by a deprecated positional argument (`Sync_AST_To_Handles`, Run_Locations appended with `No_Loc` at line 5139). The LLRs speak of options; see question Q1.

### Row 8524: reachable (reclassified in fix round 2; closed by a test, coverage not re-measured)
- 8524 MC/DC: gnatcov's unpaired condition is SCO #7000, `Cmd.Is_Topic_Mode (Resolved_Cmd)` at line 8522 (`coverage="-"`: never evaluated TRUE). Round 1 called the operand dead; that was wrong. Public `Root.Set_Mode` (root_command.ads) accepts `Mode_Topic` and applies it to the ROOT. Step 6.2 (root_command.adb:7510) only short-circuits `Topic_Id /= Root_Id`, so a root topic bypasses it and reaches the no-handler decision with the topic operand TRUE.
- Closed by `Test_Root_Topic_Without_Handler_Is_Not_An_Error` (llr_13_help_topics.9, test-verified): root in `Mode_Topic`, no handler, `Run` gives exit 0 and empty stderr (no forgotten-handler diagnostic). Nothing else is asserted: the LLR states no stdout for a topic.
- Fix round 4: up to fix round 3 the test built its root with `Plain_App`, whose `New_App` attaches `Root_Handler`; the status was then not `Exec_No_Handler` and line 8522 was never evaluated, so the row was not closed. The test now builds the root with `Root.New_Root_Command` (default `Handler => null`).
- The 8598-8600 rows stay U (topic leak) until measured again; do not presume them closed.

### Open rows: reachable, LLR exists, not closed
- 8581 MC/DC (`Translator_Records.Contains (Reported_Number)`, llr_7_exit_codes.20, test-verified). **Blocked by production defect D-a** (finalizer error after a handler-chosen exit code changes the run's exit code; llr_1_cmd.22 / llr_7_exit_codes.20); the test comes with the code fix. Fix round 2 deleted `Test_Reported_Error_After_Chosen_Exit_Same_Code`: with the same code 4 on both sides it could not discriminate the lowest-number rule, and its finalizer diagnostic is not a translator callback, so it over-claimed llr_7_exit_codes.20. No coverage-only test (human rule).
- **Defect D-a (P1, code vs LLR, not fixed: src is out of scope)**: a finalizer error numbered after the handler's chosen exit 4, with its own code 2 (default usage code), makes the run exit **2**, not 4. llr_7_exit_codes.20 says the exit code is that of the lowest-numbered error, and the handler's chosen exit is numbered before the finalizer's error. Evidence: probe run on b3eb9e3c (stderr `error: finalizer reported an error`, code 2). Cause: `Run_Core`, lines 8578-8583, returns `Reported_Code` whenever a reported error exists and the translator-record exception does not apply. A test asserting 4 cannot pass; a test asserting 2 would pin the defect. Human decision needed.
- 7973, 7980 (On_Post_Parse raise / reject after a recorded conversion error): **blocked by defect D-b (rejection and raise variants); the exact-stderr test comes with the code fix.** Fix round 3 deleted `Test_Post_Parse_Raise_After_Binding_Error` and `Test_Post_Parse_Reject_After_Binding_Error`: llr_3_hooks.14 and .18 both say the recorded failure keeps its message (and, for .14, the rejection's message follows after "; "), and `Post_Parse_Hook_Raised` / `Post_Parse_Hook_Rejected` (root_command.adb ~7970-7982) write only the hook's own message, so a test could not assert those clauses and would pin the defect if it asserted their absence. Both were closed rows before; they reopen.
- **Defect D-b (P2, code vs llr_3_hooks.14 and .18)**: when an On_Post_Parse hook raises or rejects after a failure already recorded by the binding steps (e.g. a conversion error), the run exits with the recorded code but the recorded failure's diagnostic is never written. `Post_Parse_Hook_Raised` calls only `Report_Raised_Hook` and `Post_Parse_Hook_Rejected` calls only `Emit_Hook_Rejection`, while the provider branch (~7961-7966) calls `Emit_Diagnostics` first. llr_3_hooks.18: the first failure "keeps its status, message and exit code"; llr_3_hooks.14: the rejection's message follows the recorded message after "; ". Observed counter-case: an On_Validation_Failure hook that raises DOES keep the first failure's message on stderr (`Test_Validation_Failure_Hook_Raise_Keeps_Usage_Code` asserts it).

### Tagging notes (for review)
- The collector tests assert exit 0: llr_8_parse.40 says the occurrence is collected, not that it is a usage error. Basis is the contrast with Strict mode's usage-error exit.
- The built-in `-V` test and the `--version` output were removed (fix round 1). The user `-V` test keeps only the collision: `-V` runs the user flag, the handler runs, stdout is empty (llr_1_cmd.15).
- The two post-parse tests (raise and reject after a recorded binding error) were deleted in fix round 3 (D-b). The remaining `llr_3_hooks.18` tests assert the clauses their path satisfies: validation failure keeps code 2, keeps its message, reports the raise; validation success raise exits 3 and is reported. The `llr_3_hooks.2` tag was dropped from the success-raise test (it does not assert the ordering clauses of .2).
- Positional order of the `warning` and the handler is not observable from captured streams; the deprecated-command tests assert only that the command ran.

### Spec-vs-code questions (for the human)
- Q1: a deprecated positional argument prints `option '<name>' is deprecated` (the option path at 8166-8177). llr_15_diagnostics.12 covers option occurrences only. Should positionals warn, and with which wording?
- Q2: answered by the human (fix round 1): no LLR for version output yet; a `--version` output LLR comes in a later lot, version requests are root-only.
- Q5 = defect D-a (P1 candidate, code vs llr_7_exit_codes.20): a reported error numbered after a handler-chosen exit with a different code makes the run exit with the reported error's code (probe: 2 instead of 4). See "Open rows: reachable, LLR exists, not closed".
- Q6 = defect D-b (P2, code vs llr_3_hooks.18 reading): when an On_Post_Parse hook raises after a recorded binding error, the run exits with the recorded code but never writes the recorded diagnostic: `Post_Parse_Hook_Raised` (root_command.adb ~7970-7975) calls only `Report_Raised_Hook`, while the provider branch (~7961-7966) calls `Emit_Diagnostics` first. The LLR says the first failure "keeps its status, message and exit code" and does not state whether its message is written. Intended?
- Q3: a version request on a sub-command (`sub -vV`) falls through to the sub-command. Intended? No LLR says.
- Q4: 7881 and 7892 are dead (see "Open rows: unreachable"). Remove the `Character'Val (0)` guard at the consumers, or keep it for a future spelling?

### Gates, fix round 1 (HEAD 71b562f9)
Round gate: standard suite, validate-reqs, trace-check (backends and coverage are for the final P7d gate).
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`) | RC 0; 2796 run, 0 failed (includes the 2g agent's tests registered in the same tree) |
| `gmake validate-reqs` | RC 0; 0 errors; 12 W-RS3 "shall"-count warnings in `requirements/llr/*.yaml`, present before this lot (no requirement file changed since ec454841) |
| `gmake trace-check` | RC 0; 52 files, 0 errors, 0 warnings |

### Gates, lot P7d-2k first round (HEAD after 1062e557 plus the other agent's c335aa3f and 58bea331)
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`) | RC 0; 2789 run, 0 failed |
| `run-all-backends.sh uxstring wide_wide_string vss` | `ok` ×3, 0 failed assertions |
| `gmake all-coverage` / `check-coverage` | `root_command.adb` 467 → 445 (ratchet 430, still red); `execution_machine.adb` 3 and `.ads` 3 unchanged (red, outside 2k). Measured before fix round 1; not re-measured |
| `gmake validate-reqs` | RC 0; migration map unchanged |
| `gmake trace-check` | RC 0; 52 files, 0 errors, 0 warnings |

### Gates, fix round 2 (Terra r2)
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`) | superseded: that run used a stale binary (the build had failed on an unused `with`); see fix round 3 |
| `gmake validate-reqs` | RC 0; 0 errors |
| `gmake trace-check` | RC 0; 52 files, 0 errors, 0 warnings |
| coverage / backends | not run (final P7d gate); row 8524 closure is by analysis, not re-measured |

### Gates, fix round 3 (Terra r3)
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`, fresh build) | RC 0; 2796 run, 0 failed; the 12 `Run_Core` routines ran, root-topic test included |
| `gmake validate-reqs` | RC 0 |
| `gmake trace-check` | RC 0; 52 files, 0 errors, 0 warnings |
| coverage / backends | not run (final P7d gate) |

### Gates, fix round 4 (Terra r4, test commit 139e781b)
| Step | Result |
|---|---|
| standard suite (`aclida_cli_tests`, fresh build) | build RC 0; run RC 0; 2795 run, 0 failed; the 11 `Run_Core` routines ran |
| `gmake validate-reqs` | RC 0 |
| `gmake trace-check` | RC 0; 52 files, 0 errors, 0 warnings |
| coverage / backends | not run (final P7d gate); rows 8161 (reopened) and 8524 (now reached with no handler) not re-measured |

Final adversarial pass (fix round 4): each of the 11 routines read against the full text of its cited LLR (llr_15_diagnostics.12, llr_3_hooks.18, llr_8_parse.40, llr_7_exit_codes.20, llr_13_help_topics.9, llr_1_cmd.15). All go through `Root_Command.Run` with captured sinks; none asserts a converse; none pins D-a or D-b. `Builtin_Version_Short_Name` (root_command.adb:1595) keeps the built-in `-V` when no user flag takes it, and the built-in prints `app (no version set)` when no version is set, so the user `-V` test (empty stdout) discriminates. Table row 8503-8505 now lists only llr_3_hooks.18 (the .2 tag was dropped in fix round 1).

## P7d-2g result (2026-11-23)

Scope: region 2g, lines 4531-4900 (`Constraint_Diagnostic`). Tests only; no production change, no Xcov. LLR change: llr_15_diagnostics.7 amended by human decision (commit 2d17cccb, see "Human decisions A1-A3").

### Human decisions A1-A3 (2026-11-23)
Review r2 found that `Test_Requires_All_Unconditional` claimed "a help line for each missing argument" while pinning one combined line, and the code emits ONE insertion span for the rule, not one per missing argument. Decisions, applied to llr_15_diagnostics.7 (verification stays `test`; one `meta.decision` line each):
- **A1, LLR amended to the code.** requires/implies/co-occurring: one insertion span for the rule (label `add it here` for one missing argument, `add them here` for several, `add one of them here` when one of several is enough) and one `help` line naming every missing argument in declaration order (`add '--ssl', '--debug'` / `add one of ...`). Matches root_command.adb:4801-4835.
- **A2, command-line order.** Several forbidden arguments present: primary span on the first in command-line order, secondary span on each other one.
- **A3, command-line order.** Several requiring options: primary span on the first in command-line order, secondary span on each other one.
- **Production defect D-c (later lot, not pinned):** the code chooses the primary span by rule order, not command-line order: forbidden loop `K = 1` (root_command.adb:4770) and requirer loop `K = 1` (4789, 4795) walk `Involved` order. A test where rule order and command-line order coincide would also pass under the defect and cannot verify the clause, so none was added.
- **Two further code defects, kept for a production lot, not pinned:** (i) value rule + `With_Message` + missing argument: the code makes the value span primary (LLR: insertion primary, value secondary); (ii) value-condition rule with no forbidden and no missing target: the code says "the combination of ... is not allowed" (LLR: the built message states the condition first).

### Start state
Start state (HEAD e4b45bbe, `gmake all-coverage` at 11:45): 15 open gnatcov elements in the region (statement/decision/condition with `-` or `!`). The 10:51 XML used before showed 19; 4619 and 4686 (4 elements) closed since, after the single-argument one-of tests of 13b89a06 (not isolated).
Checker `root_command` (`gmake check-coverage COVERAGE_FILES=aclida-cli-commands-root_command.adb`): 429 non-exempted (ratchet 430; 445 after P7d-2k). Unchanged by this lot.

### Commit audit (98c62814, 13b89a06, file `aclida_constraint_shapes_tests.adb`)
- Every `--@covers` tag names a `verification: test` LLR (9.3, 9.13, 9.15, 15.7); the exact stderr, exit code 2 and no-handler are asserted in every routine.
- Over-claim fixed in f41e6067: `Test_Value_Then_Presence_Fault` tagged llr_9_val.14 (AND), but asserts only that the rule fires when both hold; the AND's both-must-hold clause is not asserted. Tag and comment corrected; no assertion changed.
- No converse readings, no internal seams. All other claims checked against the LLR text.

### Closed rows
None. No test added: every open element below is unreachable, blocked by a production defect (D-c, the value-and-message defect, the bare-value-wording defect), or has no LLR for its text.

### Open rows (15 elements at HEAD e4b45bbe)
| Line | Element | Disposition | Evidence |
|---|---|---|---|
| 4571 | decision `Rule.Condition /= null` | UNREACHABLE (null reference never fails) | the public `Typed_Rule` fields and `Rule (Cond, Eff)` do accept a null `Cond`; `Evaluate_With_Blocking` returns success for a null condition (typed_rules.adb:224-226), so the rule never fails and `Constraint_Diagnostic` (called only on `Is_Failure`, root_command.adb:8438-8440) never sees it |
| 4575 | decision `Rule.Effect /= null` | UNREACHABLE (null reference never fails) | the public `Typed_Rule` fields and `Rule (Cond, Eff)` do accept a null `Eff`; a null effect returns success (typed_rules.adb:238-242), so the same failure-path argument applies |
| 4609 | condition `Rule.Condition /= null` (4992) | UNREACHABLE (False outcome) | `Has_Value_Role` is only set from a condition, so it is always true there |
| 4609 | conditions `N_Forbidden > 0` (4994), `N_Missing > 0` (4995); decision (4988) | BLOCKED by question 3 | the MC/DC pair needs a value-condition rule with no forbidden and no missing argument and no message: only the bare-Fail shape below |
| 4727 | condition `Has_Value_Role` (5055) | BLOCKED by question 3 | needs a value condition plus two conditions, no message, bare Fail |
| 4727 | decision `N_Conds >= 2` (5051) | NO LLR | needs a bare conditional Fail (one presence condition, no message); llr_9_val.17 requires auto-generated messages shown but states no wording |
| 4737 | decision `N_Conds >= 1 and then Has_Value_Role` (5058); statements 4738 (5062), 4756 (5074); decision 4754 (5065) | BLOCKED by question 3 | reached only by a value condition with a bare Fail (no forbidden, no missing, no message) |
| 4770 | decision `K = 1` in the forbidden span loop (5080) | blocked by defect D-c (primary span by rule order, not command-line order) | the False outcome needs two forbidden arguments; A2 now fixes the span rule (first in command-line order) and the code uses rule order |
| 4789 | decision `K = 1 and then not Condition_Shown` (5097) | blocked by the value-and-message defect (human: production lot) | the True outcome needs a value condition, a missing argument and a message: the code makes the value span primary, the LLR wants the insertion span primary |
| 4795 | decision `K = 1 and then not Condition_Shown` (5103) | blocked by defect D-c (primary span by rule order, not command-line order) | MC/DC for K needs two presence requirers; A3 now fixes the span rule (first in command-line order) and the code uses rule order |

Reachable rows with a test-verified LLR and an unambiguous, LLR-stated expected output: none. The value-condition shapes that would close 4994/4995/5055/5058/5065 have no LLR-stated wording (question 3).

### Spec-vs-code findings (for the human; not pinned by any test)
1. **Confirmed mismatch: spans of a value rule with a message and a missing argument.** Code (root_command.adb:4786-4806): `Condition_Shown` is set only in the built-message branch, so a `With_Message` rule never sets it. The value span becomes primary (`Primary => K = 1 and then not Condition_Shown`) and the insertion span secondary. llr_15_diagnostics.7 bullet 3: for a value rule the condition-value span is secondary and the insertion span is primary for a missing argument, and "the message ... is the message line unchanged while the spans and labels stay". Confidence: high (the LLR's "spans stay" is the basis).
2. **Decided (A2), defect D-c: several forbidden arguments.** Code (root_command.adb:4768-4771): `if K = 1 then Primary else Secondary` in rule order. The LLR now says the first in command-line order is primary. Not pinned.
3. **Question: wording of a value rule with no forbidden and no missing argument** (bare Fail, no message). Code (root_command.adb:4737-4748, 4754-4764): "the combination of '--age' is not allowed" plus note "condition of the rule: ...". llr_15_diagnostics.7 bullet 3: "a rule whose condition reads a value: the built message states the condition first". This wording does not state the condition first and is not one of the three named forms. Decides the wording of rows 4737-4754 and 4994/4995/5055.
4. **Decided (A3), defect D-c: several presence requirers** (`A and B requires C`). Code (root_command.adb:4787-4796): first requirer in rule order primary, others secondary. The LLR now says the first in command-line order. Not pinned.

Findings 1 and 3 (and rows 4789, 4994/4995, 5055, 5058, 5065) are code defects for a production lot by human decision, not LLR questions; findings 2 and 4 (rows 4770, 4795) are defect D-c.

### Adversarial pass over the 8 routines (after A1-A3)
Each routine read against the amended text of llr_15_diagnostics.7 and the cited llr_9_val clauses; every one goes through `Root_Command.Run` with captured sinks (exact stderr, exit code 2, no handler).
- Fixed: `Test_Requires_All_Unconditional` header now names the amended A1 clause (assertion unchanged: one `add them here` insertion span, one help line `add '--ssl', '--debug'`).
- Fixed: `Test_Requires_One_Of_Present` and `Test_Requires_Single_Present` still quoted the replaced clause "an insertion span and a help line for each missing argument"; headers now name the A1 clause and state that the command-line-order clause for several requirers is not claimed. Assertions unchanged.
- No change: `Test_Forbid_Unconditional` (one forbidden argument: A2 not claimed), `Test_Mutually_Exclusive_Reversed` (last occurrence primary, first secondary with the label), `Test_Value_Condition_Requires_One_Of` / `_Single` (value-rule clause: condition first, value secondary, insertion primary), `Test_Value_Then_Presence_Fault` (value primary, presence secondary, `With_Message` message line unchanged; its header claims only these, not "spans and labels stay": no labelled span and no no-message baseline are asserted, fixed in fix round 1).
- No test pins rule order, none pins the two further defects, none asserts a converse.

### Misclassifications in the lot table (section 3)
- Row count "R27 U0" is wrong: 3 elements are unreachable (4571, 4575, 4992), 1 has no LLR (5051), and the rest are blocked (table above).
- 4571/4575 `/= null` decisions show `-` with condition `.`: gnatcov does not register an outcome for them; the False outcome (a null reference) cannot reach the diagnostic: a null condition or effect evaluates to success.

### Gates (this lot)
| Step | Command | RC | Result |
|---|---|---|---|
| 1 | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 0 | 2795 run, 2795 successful, 0 failed assertions, 0 unexpected errors |
| 2 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` | not returned (detached job) | `ok: backend uxstring / wide_wide_string / vss — 2795 tests passed` each; script exited, tree clean |
| 3 | `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 0 | XML refreshed |
| 3 | `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 2 | ratchet regression `aclida-cli-execution_machine.adb` and `.ads` 0 -> 3: pre-existing (same at HEAD e4b45bbe; not in this lot) |
| 3 | `check-coverage` scoped to `aclida-cli-commands-root_command.adb` | 2 | 429 non-exempted; exit 2 is by design (the scoped gate fails on any non-exempted violation); the ratchet is 430, so the count passes it |
| 4 | `gmake validate-reqs` | 0 | 57 files, 0 errors; 12 W-RS3 "shall"-count warnings (pre-existing) |
| 4 | `gmake trace-check` | 0 | 52 files, 0 errors, 0 warnings |
| 5 | after A1-A3 (HEAD 2d17cccb + header fixes): `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 0 / 0 | 2795 run, 2795 successful, 0 failed assertions, 0 unexpected errors |
| 5 | after A1-A3: `gmake validate-reqs`, `gmake trace-check` | 0 / 0 | 57 files 0 errors (12 W-RS3 pre-existing); trace 52 files, 0 errors, 0 warnings; migration map unchanged by the second run |

## P7d-L2 result (KI-048, 2026-11-23)

Scope: the reachable no-LLR rows of `root_command.adb` (human decision 2026-11-22). Requirements and tests only; no `libs/*/src` change, no Xcov exemption, no baseline change. Commits: `039338bc`, `5a32e28e`, `f2706658`, `752ebc31`, `e6c661cd`, `44899b61`, `4a39de58`, `0bd43842` (LLR and tests written by the earlier round), `0f87c0dd` (audit fixes, below).

### Audit of the earlier commits
- LLR texts checked against the code: `llr_12_help.31` and `.32` (root_command.adb 3374-3464; `Max_Option_Field_Specs` = 16, `Length` is `Natural`, so the test's length 17 is in range), `llr_1_cmd.56`/`.57` (7906-7925 output text), `.59` (bundled `-V` on the root), `.60`, `.61`, `.62`, `llr_20_shell.61`, `llr_9_val.35`, `llr_15_diagnostics.15`, `.16`, `.17`.
- `llr_15_diagnostics.15` (deprecated option not given is silent) is stated as its own clause, the counterpart of `.12`; it is not a converse reading. Accepted.
- `llr_1_cmd.58` (version on a sub-command is an unknown option) is review-only and its `status` says `implemented`, while the code still answers `--version`/`-V` before `--` (`Should_Early_Exit`, root_command.adb 1282-1286). Defect D-h; see Q4.
- Over-claims fixed in `0f87c0dd` (tests only):
  - `Test_Warning_And_Error_Rules_Together` (`llr_9_val.35`) pinned the full render of both diagnostics (order, excerpts). Now asserts that both lines are written, the usage exit code and no handler.
  - `Test_Rule_Names_Environment_Option` (`llr_15_diagnostics.16`) pinned an excerpt. Fix round 1 (Terra r1): now asserts only that `'--yaml'` is quoted in the diagnostic and that `--yaml` is named once, so no span or label names it. The caret count is gone.
  - `Test_Failed_Shortcut_Ends_Run_Without_Handler` (`llr_20_shell.61`) pinned wording no LLR states. Now asserts an `error:` first line and the provider's failure text.
  - `Test_Delimited_Environment_Field_Has_No_Span` (`llr_15_diagnostics.17`) pinned the field wording `value 'x' is not an integer ...`, stated by no LLR. Now asserts the `error: ` prefix and no excerpt.
  - `Test_Deprecated_Option_Not_Given_Is_Silent` (`llr_15_diagnostics.15`) asserted a handler run and an empty stderr. Fix round 1: now asserts only the absence of `deprecated` text (no exit code, which the LLR does not state).
- `Test_Get_Path_String_Context_Overload` (`llr_1_cmd.62`): the extra non-empty-path assertion was removed in fix round 1 (the LLR states only equality); the exit-code assertion was removed too. The capturing handler's run is kept as a precondition.
- Fix round 1 (Terra r1), also in `aclida_root_command_branch_tests.adb`: `Test_Bundled_Version_Short_Spelling` gained the exit-code assertion of llr_1_cmd.59 for the `-qV` run without a version. `Test_Null_Handler_Subcommand_Like_No_Handler` lost a `Handler_Calls = 0` check that asserted nothing (no handler is attached in that test).
- `Test_Options_Format_Equality` asserts that configs differing in placement or separator are not equal. Resolved by the human (r1): llr_12_help.31 is now stated as "equal if and only if they have the same length and, for every position, the same field, placement and separator" (commit with `docs(requirements): state the options-format equality as an if-and-only-if`). The per-position branch of `=` (row 3374) needs those cases.

### Fix round 2 (Terra r2 findings, 2026-11-23)
- **R2-1** `Test_Options_Format_Equality` (`llr_12_help.31`): added the pair that differs from the default only in `Fields (1).Field` (placement and separator checked equal by an assertion, so the variant is field-only), next to the placement-only and separator-only pairs. Added the clause's other direction: a difference beyond `Length` (`Fields (Length + 1)`) leaves the configurations equal, since the "if and only if" counts only positions within the length.
- **R2-2** `Test_Rule_Names_Environment_Option` (`llr_15_diagnostics.16`): the rule is now `Rules.Rule (Effects.Must_Not_Have ([Yaml]))` (condition `Always`, so no other option is involved; the environment option is present, so the rule fails). The diagnostic of that shape is `'--yaml' cannot be used here` with the help line `remove '--yaml'`; `Point_At_Word` finds no run location and attaches no span. No public `Typed_Relationships` shape names a single option and fails (`Mutually_Exclusive`, `Co_Occurring`, `Requires (X, X)` never fail for one present option; `Conflicts (X, X)` names it twice and is degenerate), so the typed rule is the tightest honest shape. The command line carries a registered word (`--json`) that no rule involves, so a span attached to a command-line word would render an excerpt. Asserted: the first line (the message) contains `'--yaml'`; the whole stderr has neither a `  |` gutter nor a `^` caret. The count of `--yaml` is gone (the help line quotes the name too). `llr_15_diagnostics.16` now says "a relationship or typed rule" (as `.7` does; `Constraint_Diagnostic` serves both), so that the shape is within the statement.
- Own pass, every routine of the lot read against the full text of its clauses and against the code:
  - `llr_12_help.32`: the validity function is an if-and-only-if (every rule returns False, the end returns True), and the test asserts acceptance of the default, of length zero and of a description on a new line. The LLR said "only when", which does not claim acceptance. It is now stated "if and only if all of the following hold" (decision note updated). The test gained every field other than the three identifiers on the left (arity, default, allowed, environment, deprecated), not only arity.
  - `Test_Delimited_Environment_Field_Has_No_Span` (`llr_15_diagnostics.17`): the run now carries a registered word (`--verbose`) and the check covers the caret as well as the gutter, so the absence of an excerpt is not an artefact of an empty command line.
  - Checked, no change: `llr_1_cmd.56/.57/.59` (the `-V` clause "where no application flag takes `-V`" is a condition of the code at `Should_Early_Exit`/`Builtin_Version_Short_Name`, not asserted), `.60` (equality of code, stdout, stderr against the overload without a handler), `.61` (handler count of the returned engine before and after the attach; true until D-l), `.62` (the two overloads, the same path of the context), `llr_9_val.35` (`warning: ` and `error: ` prefixes are the two severities; no order), `llr_20_shell.61` (code `shortcut-error` is not rendered; the first line is an error with the provider's text; the follow-on diagnostic is not pinned). `llr_15_diagnostics.15`: kept as accepted in r1 (no handler or exit assertion; a guard that the handler runs was tried and removed, the clause states only the absence of the warning).
  - No test pins D-a..D-l. State: `Set_Env` calls are recorded and undone by `Restore_Env` in `Tear_Down`; the counters and captured values are reset in `Set_Up`.

### Rows
| Row (root_command.adb) | Behaviour | LLR (verification: test) | Test | Closed? |
|---|---|---|---|---|
| 666 `Field_Loc` | field of an environment value with no command-line word has no span | llr_15_diagnostics.17 | `Test_Delimited_Environment_Field_Has_No_Span` | yes |
| 1534 `Get_Engine` | engine as it holds the handlers at the call | llr_1_cmd.61 | `Test_Get_Engine_Holds_Attached_Handler` | yes; by-value copy is Q5 |
| 2038 `Add_Subcommand`, null `Handler` | registered as without a handler | llr_1_cmd.60 | `Test_Null_Handler_Subcommand_Like_No_Handler` | yes |
| 3124 `Get_Path_String` (context) | same text as the path overload | llr_1_cmd.62 | `Test_Get_Path_String_Context_Overload` | yes |
| 3374 `"="` on `Options_Format_Config` | structural equality | llr_12_help.31 | `Test_Options_Format_Equality` | yes |
| 3418 `Is_Valid_Options_Format_Config` | validity rules 1-5 | llr_12_help.32 | `Test_Options_Format_Validity` | yes (the `Set_` assertion is P7e) |
| 4447 `Typed_Name_Of` | option with no command-line word named by its declared name | llr_15_diagnostics.16 | `Test_Rule_Names_Environment_Option` | yes |
| 6859 | warning rule next to an error rule | llr_9_val.35 | `Test_Warning_And_Error_Rules_Together` | yes |
| 7345, 7346, 7350 | shortcut provider `Failed` without a raise | llr_20_shell.61 | `Test_Failed_Shortcut_Ends_Run_Without_Handler` | yes |
| 7911, 7912 | version output with and without a version | llr_1_cmd.56, .57 | `Test_Version_Flag_Prints_Version`, `Test_Version_Flag_Without_Version` | yes |
| 7897 | `Version_Wanted`, short-spelling operand (false side: user `-V`) | llr_1_cmd.15 (existing), .59 | `Test_User_Dash_V_Takes_Precedence` (`aclida_run_core_tests`, 2k), `Test_Bundled_Version_Short_Spelling` | yes, by analysis; the file count is in the gate section |
| 8161 | deprecated option declared, not given | llr_15_diagnostics.15 | `Test_Deprecated_Option_Not_Given_Is_Silent` | yes |
| 7906 | version request on a sub-command (false side) | llr_1_cmd.58 (review-only, D-h) | none: sub-command case not tested by decision | **open**, Q4 |
| 7548 | root in `Mode_Topic` reaches the unknown-command check | none | none | **open**, Q1 |
| 7580 | empty or dash-leading first word after a command with sub-commands | none | none | **open**, Q2 |
| 5051 | `N_Conds >= 2` in a bare `Fail` | none | none | **open**, Q3 |
| 8165 | `First.Word.Arg = 0` | excluded (defect D-g) | none | excluded |

### Questions for the human
- **Q1 (7548).** A root in topic mode with sub-commands, given an unknown first word. Step 6.5 sets `Mode_Allows_Check := False` for `Mode_Topic` (root_command.adb 7547-7548), and the comment at 7528 says topic is unreachable there. It is reachable for the root through the public `Root.Set_Mode` (Step 6.2 skips only non-root topics, 7510). So an unknown word gets no unknown-command diagnostic; what happens after that was not traced or tested. Proposed rule: a root in topic mode reports an unknown first word as an unknown command, as a non-topic root does. Not written: it would freeze the current silence.
- **Q2 (7580).** The check at 7580 is `not Is_Empty (First_Arg) and then Element (First_Arg, 1) /= '-'`. An empty first word never gets the unknown-command diagnostic; a dash-leading word is an option, not a command. For the empty word, the outcome is undecided. Proposed rule: an empty word after a command with sub-commands is an unknown command with empty text, or an unexpected argument. Dash-leading: "parsed as an option, never as an unknown command". Not written: the empty-word outcome is a choice for the human.
- **Q3 (5051).** The bare conditional `Fail` (one presence condition, no message) builds its wording from the condition count (`N_Conds >= 2`, root_command.adb 5051, the same wording question as the 2g finding 3). `llr_9_val.17` states auto-generated messages but no wording. Not written: the wording is the human's choice.
- **Q4 (7906, llr_1_cmd.58, defect D-h).** The code answers `--version` and `-V` before `--` on every command (`Should_Early_Exit`, root_command.adb 1282-1286); `Run_Core` answers bundled `-V` on the root only (7906). `llr_1_cmd.58` (root-only, the decided rule) is review-only, and its `status` reads `implemented` although the code does not meet it. Should its `status` say so until the D-h lot lands? The sub-command case is not tested.
- **Q5 (`Get_Engine`, `llr_1_cmd.61`).** `Get_Engine` returns the engine by value (root_command.adb 1534-1537), so a handler attached to the returned copy does not reach the root. The LLR states the observable clause only. Keep that, or make it a design change (P7e)?

### Dispositions of the questions (human, 2026-11-23)
- **Q1 (7548), root in `Mode_Topic`:** designed out in P7e: a `Pre` on `Set_Mode` so that a topic is never the root (**D-j**). No LLR, no code change now.
- **Q2 (7580), empty first word:** the outcome is an `unknown command ''` usage error. LLR and code fix in the production lot (**D-k**). No LLR, no code change now.
- **Q3 (5051), bare conditional `Fail` wording:** folded into defect **D-e**.
- **Q4 (7906, `llr_1_cmd.58`):** `llr_1_cmd.58` is marked `status: approved` (decided, not implemented) until the D-h fix lands (commit `52996ec2`). Its sub-command case stays untested.
- **Q5 (`Get_Engine` by value):** `Get_Engine` is removed from the public API in P7e (**D-l**). `llr_1_cmd.61` and its test `Test_Get_Engine_Holds_Attached_Handler` are removed with it, in that lot. Both stay in place until then.

The rows stay as recorded above: 7548, 7580 and 5051 are open until their defects land; 7906 is open (D-h); 1534 `Get_Engine` stays closed by llr_1_cmd.61 until D-l.

### Gates (HEAD 0f87c0dd; fix round 2 gates below)
| Step | Command | RC | Result |
|---|---|---|---|
| 1 | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 0 | build 205 s; suite `SUITE_RC=0`: 2812 run, 0 failed assertions, 0 unexpected errors |
| 2 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` | not captured as a number (detached job) | `ok  uxstring`, `ok  wide_wide_string`, `ok  vss`; 2812 tests passed on each backend. `libs/cli/alire.toml` and `libs/cli/tests/alire.toml` restored with `git checkout --` |
| 3 | `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 0 | XML refreshed |
| 3 | `gmake check-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` | 2 | only regressions: `aclida-cli-execution_machine.adb` 0 -> 2, `.ads` 0 -> 2 (expected; not this lot). `root_command` not reported |
| 3 | scoped `check-coverage COVERAGE_FILES=aclida-cli-commands-root_command.adb` | 2 (by design, scoped gate) | `root_command`: 403 non-exempted violations (ratchet 430) |
| 4 | `gmake validate-reqs` | 0 | no LLR changed in this lot; migration map unchanged |
| 4 | `gmake trace-check` | 0 | 52 files, 0 errors, 0 warnings |
| 5 | `git status` | clean | commits: `0f87c0dd` (audit), plus this section's commit |

### Gates, fix round 2 (2026-11-23)
| Command | RC | Result |
|---|---|---|
| `cd libs/cli/tests && alr build` | 0 | build finished |
| `./bin/standard/aclida_cli_tests` | 0 | 2812 run, 0 failed assertions, 0 unexpected errors |
| `gmake validate-reqs` | 0 | migration map refreshed (llr_12_help.32 and llr_15_diagnostics.16 text changes) |
| `gmake trace-check` | 0 | 52 files, 0 errors, 0 warnings |

### Fix round 3 (Terra r3, 2026-11-23)
- `Test_Get_Path_String_Context_Overload` (`llr_1_cmd.62`) asserted that the capturing handler runs once, which is not a clause of .62. Now the two captured values start as distinct sentinels, the handler-count assertion (and the counter increment in `Capture_Path`) are gone, and only the equality of the two overloads is asserted; it fails if the handler never fills both values, without claiming a handler invocation.
- Last scan of the file for an assertion beyond its cited clauses: none left. The remaining non-clause assertion is the field-only guard in `Test_Options_Format_Equality`, which checks the test's own variant (placement and separator unchanged), not behaviour.
- Gates: `alr build` RC 0; `./bin/standard/aclida_cli_tests` RC 0, 2812 run, 0 failed assertions, 0 unexpected errors; `gmake trace-check` RC 0, 52 files, 0 errors, 0 warnings.
