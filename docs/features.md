# Aclida CLI Framework — Feature Catalog

**Scope:** This document lists the capabilities of the `Aclida.CLI` library as of the current development state.  It is derived from the public Ada specifications in `libs/cli/src/`, the EARS requirements in `requirements/` (the StrictDoc `.sdoc` files under `docs/requirements/` are lineage only; legacy UIDs such as `FUNC-CMD-016` resolve through `docs/requirements-migration-map.md`), the architecture decision records in `docs/adr/`, and the example applications in `libs/cli/examples/`.

**Status legend:**
- **Implemented** — present in the source tree and usable today.
- **Draft** — requirement exists, design is underway, API may not be fully wired into `Run()`.
- **Approved** — requirement accepted, scheduled for an upcoming phase.
- **Partial** — core pieces exist, but the feature surface is still being completed.

---

## 1. Commands & Application Structure

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Root command entry point** — `New_Root_Command`, `Run()` and automatic built-in flags. | Implemented | `FUNC-CMD-011`, `libs/cli/src/aclida-cli-commands-root_command.ads` |
| **Hierarchical subcommands** — unlimited nesting depth (`app remote add origin`). | Implemented | `FUNC-CMD-001`, `FUNC-PARSE-022`, `Aclida.CLI.Command` |
| **Direct mode** — root command with positional arguments only, no subcommand resolution. | Implemented | `FUNC-CMD-006`, `Command_Mode = Mode_Direct` |
| **Hybrid mode** — subcommands checked first, then positional arguments. | Implemented | `FUNC-CMD-007`, `Command_Mode = Mode_Hybrid` |
| **Command aliases** — multiple names for the same command, case-insensitive matching. | Implemented | `FUNC-CMD-002`, `FUNC-CMD-008` |
| **Command categories** — group commands under labeled headers in help output. | Implemented | `FUNC-CMD-003`, `FUNC-HELP-009`, `FUNC-HELP-012` |
| **Category descriptions** — short or long explanatory text rendered with a category header. | Implemented | `FUNC-HELP-012` |
| **Category display priority** — control ordering of command and option category groups. | Implemented | `FUNC-HELP-009`, `Set_Command_Category_Display_Priority`, `Set_Option_Category_Display_Priority` |
| **Hidden commands** — commands that exist but are omitted from help listings. | Implemented | `Command.Hidden`, `Set_Hidden` |
| **Deprecated commands** — commands marked with a deprecation message. | Implemented | `Command.Deprecated`, `Set_Deprecated` |
| **Long descriptions** — extended multi-line description shown in a command's own help. | Implemented | `FUNC-HELP-011`, `Set_Long_Description` |
| **Built-in `help` subcommand** — `app help`, `app help cmd`, `app help cmd subcmd`. | Implemented | `FUNC-CMD-013` |
| **Built-in `version` subcommand** — alternative to `--version` flag. | Implemented | `FUNC-CMD-014` |
| **Deferred help/version conflict resolution** — if `-h` or `-V` is taken, built-ins fall back to `-?` or long-form only. | Implemented | `FUNC-CMD-015` |
| **Command prerequisites** — declarative prerequisite chain evaluated before handler execution. | Implemented | `FUNC-CMD-016`, `cmd-prerequisites.sdoc`, `Aclida.CLI.Prerequisites` |
| **Extensible metadata** — key/value store on the root command. | Implemented | `Set_Metadata`, `Get_Metadata`, `Has_Metadata` |
| **Version & author metadata** — `Set_Version`, `Add_Author`, `Set_Authors`. | Implemented | `FUNC-CMD-010`, `FUNC-CMD-011` |
| **Epilogue text** — free-form bottom-of-help text (examples, links, copyright). | Implemented | `FUNC-HELP-010`, `Set_Epilogue` |
| **Exit code declaration** — named exit codes per command (`Add_Exit_Code`), conventional bundles (`Set_Exit_Code_Style`: Plain/Sysexits), `Exit status:` help section (ascending code order, opt-in; prerequisite for MAN-PAGE-GEN). | Implemented | `REQ-EXIT-001`..`REQ-EXIT-009`, `Aclida.CLI.Command`, `Aclida.CLI.Help` |

---

## 2. Argument Types

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Polymorphic argument hierarchy** — `Abstract_Argument` → `Argument`, `Option`, `Flag`. | Implemented | `FUNC-PARSE-016`, `ADR-0011`, `Aclida.CLI.Arguments` |
| **Positional arguments** — required/optional, with arity, default values and type validation. | Implemented | `FUNC-PARSE-002`, `FUNC-VAL-007` |
| **Named options** — short (`-p`), long (`--port`) or both; value-required or optional. | Implemented | `FUNC-PARSE-004`, `FUNC-PARSE-021` |
| **Boolean flags** — `--verbose`, `-v`, occurrence counting, default value. | Implemented | `FUNC-PARSE-004`, `FUNC-PARSE-010`, `New_Flag` |
| **Negatable flags** — automatic `--no-<flag>` counterpart unless suppressed. | Implemented | `FUNC-PARSE-010`, `No_Negation` parameter |
| **Flag occurrence counting** — `-vvv` yields count 3 via `Get_Flag_Count`. | Implemented | `FUNC-PARSE-010`, `Flag.Occurrence_Count` |
| **Variadic arguments/options** — exact, min, max, range, unbounded arity. | Implemented | `FUNC-PARSE-003`, `FUNC-PARSE-014`, `Aclida.CLI.Arity` |
| **Variadic separator `++`** — terminates variadic value collection, allowing trailing options. | Implemented | `FUNC-PARSE-020` |
| **Multiple values per option** — repeated (`--file a --file b`) or delimiter-separated. | Implemented | `FUNC-PARSE-011`, `FUNC-PARSE-015` |
| **Option aliases** — multiple short or long aliases for one option. | Implemented | `FUNC-PARSE-009` |
| **Hidden / deprecated / internal options** — visibility levels excluding items from help. | Implemented | `FUNC-PARSE-012`, `Set_Hidden`, `Set_Deprecated` |
| **Group IDs** — mutual-exclusion grouping identifier on arguments. | Implemented | `Abstract_Argument.Group_ID`, `Set_Group_ID` |
| **Option categories** — group options under labeled headers with optional descriptions. | Implemented | `FUNC-HELP-009`, `FUNC-HELP-012`, `Set_Category` |
| **Inherited options** — options that propagate to subcommand help as "Inherited Options:". | Implemented | `Set_Inheritable`, `Set_Show_Inherited_Options` |
| **Captured-handle pattern** — factory returns `Argument_Access` / `Flag_Access` used directly in handlers (no name/index lookup). | Implemented | `FUNC-HCAA-001..005`, `ADR-0015` |

---

## 3. Parsing & POSIX/GNU Syntax

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Lexer/Parser/AST architecture** — separate tokenization and AST construction. | Implemented | `ADR-0007`, `Aclida.CLI.Parsing.Lexer`, `Aclida.CLI.Parsing.Parser`, `Aclida.CLI.Parsing.AST` |
| **POSIX short options** — `-f`, `-p 3000`, `-p3000`. | Implemented | `FUNC-PARSE-001`, `FUNC-PARSE-017` |
| **GNU long options** — `--flag`, `--port=3000`, `--port 3000`. | Implemented | `FUNC-PARSE-001`, `FUNC-PARSE-021` |
| **Combined short options** — `-abc`, `-vp3000`, `-abcovalue`. | Implemented | `FUNC-PARSE-018` |
| **Arbitrary visible ASCII short option chars** — `-?`, `-@`, `-+`, `-#`, etc. | Implemented | `FUNC-PARSE-019` |
| **`--` delimiter** — forces remaining tokens to be positional. | Implemented | `FUNC-PARSE-006`, parser state `State_After_Delimiter` |
| **`++` variadic separator** — see §2. | Implemented | `FUNC-PARSE-020` |
| **Stdio marker `-`** — recognized as a positional argument token. | Implemented | `Aclida.CLI.Parsing.Parser` |
| **Nested subcommand resolution** — arbitrary depth, returns command path + remaining args. | Implemented | `FUNC-PARSE-022`, `Resolve_Command` |
| **Ambiguity resolution** — subcommands prioritized over positional args by default. | Implemented | `FUNC-PARSE-006` |
| **Unknown parameter handling** — strict (error), permissive (ignore), collector (store). | Implemented | `FUNC-PARSE-007`, `Unknown_Parameter_Mode` |
| **Conflict resolution strategy** — local priority (default), global priority, merge, strict error. | Implemented | `FUNC-PARSE-005`, `Conflict_Strategy`, `Set_Conflict_Strategy` |
| **Level-aware option access** — `Get_Option(Strategy)`, `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`, `Get_Option_Chain`. | Implemented | `FUNC-PARSE-005`, `Aclida.CLI.Context` |

---

## 4. Typed Values & Validation

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Result-pattern error handling** — no exceptions in library code; `Aclida.Results` everywhere. | Implemented | `ADR-0010`, `FUNC-VAL-005` |
| **Type-safe constrained types** — generic packages for integers, floats, fixed-point, modular, enumerations, strings. | Implemented | `FUNC-VAL-010`, `ADR-0009`, `Aclida.CLI.Types.Constrained.*` |
| **Range validation** — numeric bounds, enumeration choices, string length, pattern, prefix/suffix. | Implemented | `FUNC-VAL-001`, `FUNC-VAL-006`, `Aclida.CLI.Validation` |
| **Default values** — static defaults applied when user omits the argument; shown in help. | Implemented | `FUNC-VAL-007`, `FUNC-HELP-007` |
| **Custom validators** — user-defined `String_Validator_Function` chains attached to arguments. | Implemented | `FUNC-VAL-002`, `Add_Validator`, `Validator_Chain` |
| **Built-in string validators** — `Not_Empty`, `Not_Blank`, `Max_Length`, `Min_Length`, `Alphanumeric_Only`, `Letters_Only`, `Digits_Only`, `Matches_Pattern`. | Implemented | `FUNC-VAL-006`, `Aclida.CLI.Validation` |
| **Relationship validation** — mutual exclusion, requires, conflicts, co-occurring, at-least-one. | Implemented | `FUNC-VAL-003`, `Aclida.CLI.Validation.Typed_Relationships` |
| **Value-based conditional constraints** — e.g. "if age < 18 then nightclub is forbidden". | Implemented | `FUNC-VAL-011`, `When_Less_Than_Forbids`, `When_Value_Requires`, etc. |
| **Composable conditions** — logical AND, OR, NOT over typed conditions. | Implemented | `FUNC-VAL-012` |
| **Reusable effects** — `Must_Have`, `Must_Have_One`, `Must_Not_Have`, `Fail`, `Fail_With_Message`, composite AND. | Implemented | `FUNC-VAL-013` |
| **Rule-based constraint system** — condition + effect + message + severity + fluent API. | Implemented | `FUNC-VAL-014`, `Typed_Rule`, `Add_Constraint(Rule)` |
| **Documentation facts** — license, contact, man header defaults, per-command SEE ALSO / FILES / STANDARDS / BUGS / HISTORY / custom sections, declared by the application, carried by the IR dump, rendered by aclida-doc. | Implemented | `FUNC-DOCF-001..004`, ADR-0035, `Set_License`, `Add_See_Also`, `Add_Custom_Section` |
| **Command-scoped constraints** — declare a rule on a sub-command; evaluated and documented on that command and its descendants (`Inheritable => False`: the command only); the declaration checks that every argument is visible. | Implemented | `FUNC-VAL-017`, ADR-0034, `Add_Constraint (Root, Command_Id, Rule, Inheritable)` |
| **Validation before handler invocation** — all checks run before the handler is called. | Implemented | `FUNC-VAL-009`, `FUNC-VAL-015` |
| **Type-safe handler value access** — `Has_Value` / `Get_Value` on typed constrained packages. | Implemented | `FUNC-VAL-008`, constrained-type packages |
| **Typo correction / suggestions** — Levenshtein-distance based suggestions for misspelled commands/options. | Implemented | `FUNC-VAL-004`, `Aclida.CLI.Suggestions` |

> **Validation-result migration (Track 2 A34).** The dispatching `Validate`
> operation of `Aclida.CLI.Arguments` — and every typed constrained
> argument / option / environment-variable override in
> `Aclida.CLI.Types.Constrained.{Integers,Floats,Fixed_Point,Modular,Enumerations,Strings}`
> — now returns `Aclida.CLI.Types.Validation_Result` instead of raising
> `Constraint_Error` on a validation failure. Replace a `begin … Validate …
> exception when Constraint_Error` with a result check:
> `Result : constant Validation_Result := …Validate (Arg);` then
> `Validation_Results.Is_Failure (Result)`, and read the message with
> `Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result))`.
> This aligns the API with the "failures are result values, never exceptions"
> rule (CONOPS §7.1). The conversion channel is unchanged: a bad value still
> makes `Add_Value_From_String` raise `Constraint_Error`.

> **Validator migration (RRB-F1).** `Make_Max_Length_Validator`,
> `Make_Min_Length_Validator` and `Make_Pattern_Validator` now return a
> self-contained `Parameterized_Validator`, not a `String_Validator_Function`.
> The old form `V : String_Validator_Function := Make_Max_Length_Validator (10);
> V.all (S)` becomes `V : constant Parameterized_Validator := ...;
> Apply (V, S)` (or `Add_String_Validator (Chain, V)`).  `Validator_Chain`
> bundles several string validators; `Add_Validator` attaches one validator
> to one argument.  A chain is not attached to an argument directly — run it
> with `Validate_All` / `Validate_First_Failure`, or add its validators with
> `Add_Validator`.

---

## 5. Help Generation & Formatting

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Auto-generated help** — usage line, arguments table, options table, subcommands table. | Implemented | `FUNC-HELP-001`, `Aclida.CLI.Help.Builder` |
| **13-section help pipeline IR** — `Section_Header`, `Section_Usage`, `Section_Description`, `Section_Positional_Arguments`, `Section_Options`, `Section_Inherited_Options`, `Section_Subcommands`, `Section_Environment_Variables`, `Section_Exit_Codes`, `Section_Examples`, `Section_See_Also`, `Section_Epilogue`, `Section_Custom`. | Implemented | `FUNC-HELP-001`, `REQ-EXIT-006`, `Aclida.CLI.Help` |
| **Section ordering** — override default order via `Set_Section_Order`. | Implemented | `FUNC-HELP-004` |
| **Hide/show sections** — `Hide_Section`, `Show_Section`. | Implemented | `FUNC-HELP-004` |
| **Per-section renderer overrides** — a renderer pulls its section through the `Aclida.CLI.Help` query facade and returns an `Aclida.Terminal.Terminal_Buffer` (ADR-0036). | Implemented | `FUNC-HELP-004`, `Set_Section_Renderer`, `Help.Renderer.Render_Section` |
| **Options format config** — declarative per-option field order/placement (`Option_Field`, `Field_Placement`, `Options_Format_Config`). | Implemented | `FUNC-HELP-004`, `Set_Options_Format_Config` |
| **Arity display** — `(required)`, `(optional)`, `(1 or more values)`, etc. | Implemented | `FUNC-HELP-005`, `FUNC-HELP-013`, `FUNC-HELP-014` |
| **Allowed-values display** — enumerations `[json\|xml\|text]`, ranges `[1..100]`, placeholders `<integer>`. | Implemented | `FUNC-HELP-006` |
| **Default-value display** — `(default: value)`, suppressible. | Implemented | `FUNC-HELP-007`, `Hide_Default_Value` |
| **Deprecation markers** — `(DEPRECATED)` in help and diagnostics. | Implemented | `FUNC-HELP-008` |
| **Environment-variable annotations** — `[env: VAR, sensitive, empty value accepted]`. | Implemented | `FUNC-SHELL-002-E`, `FUNC-ENV-011`, `Annot_Env` |
| **Environment-variables section** — optional standalone section for env-backed options / standalone env entities; the opt-in option-bound reserved category renders first and is repositionable/hideable per root (`Set_Option_Env_Category_Display_Priority`, `Set_Option_Env_Category_Pinned_First`, `Set_Option_Env_Category_Hidden`). | Implemented | `FUNC-ENV-010`, `FUNC-HELP-010`, `Set_Env_Section_In_Help`, `llr_17_env.22` |
| **Usage examples** — `Add_Example`, rendered in `Section_Examples`. | Implemented | `FUNC-HELP-003`, `Aclida.CLI.Help.Example_Entry` |
| **See-also cross-references** — `Add_See_Also`. | Implemented | `Aclida.CLI.Help` (`Section_See_Also`) |
| **Terminal-width aware rendering** — auto-detect or forced width, wrapping and indentation. | Implemented | `FUNC-HELP-001`, `ADR-0016`, `Aclida.Defaults.Resolved_Terminal_Width` |
| **Multi-format export** — terminal and terminal-color in the library; man page and Markdown through the external `aclida-doc` tool (`libs/docgen`) reading the Command IR dump. | Implemented | `FUNC-HELP-002`, `ADR-0023`, `ADR-0024`, `ADR-0025` |

> **Legacy help exporter migration (Track 2 A20; opaque handle A22).** The
> pre-pipeline help surface was deleted: `Aclida.CLI.Help.Formatters`, the
> `Help_Format` / `Help_Template` / `Help_Config` / `Help_Text` types, the
> registry-based `Generate_Help` overloads, `Command_Help_Data` and the
> `Format_Argument` / `Format_Option_Or_Flag` / `Format_Flag` helpers. Their
> by-value 12-31 MB IR temporaries overflowed an 8 MiB caller stack. Use
> `Root_Command.Generate_Help`, or `Aclida.CLI.Help.Builder` +
> `Aclida.CLI.Help.Renderer` over the opaque owning handle
> `Aclida.CLI.Help.Help_Document`: it is `limited` and small, the builder
> allocates its heap IR, and `Aclida.CLI.Help.Free` releases it exactly once.
> An application cannot declare the 12-31 MB IR on its stack; a custom
> section renderer receives the handle and a position, never a section record
> by value. Man/markdown rendering lives in `aclida-doc` (ADR-0024/0025).

> **Help custom renderers v2 (KI-040 closed).** A section renderer no longer
> receives a `Help_Section` by value. Old: `function (Section :
> Help.Help_Section; Width : Positive) return String_Type`. New: `function
> (Document : Help.Help_Document; Section : Help.Section_Index) return
> Aclida.Terminal.Terminal_Buffer`. Read the section through `Help.Kind_Of`,
> `Help.Title_Of`, `Help.Text_Of`, `Help.Group_Count`, `Help.Entry_Count`,
> `Help.Entry_At`, …; the width is `Help.Document_Width`; the framework's own
> rendering of a section is `Help.Renderer.Render_Section`. Return
> `Aclida.Terminal.Plain (Text)` for plain text, `Styled` / `&` /
> `Append_Newline` for styled text — never splice ANSI into a `String_Type`.
> `Help_Section`, `Section_Group`, `Group_List` and `Definition_List` are no
> longer public; `Help.Layout` keeps the `String_Type` primitives
> (`Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`, `Pad_Right`, `Percent_Of`) and
> the list primitives live in the private child `Help.List_Layout`. The handle
> is valid for the duration of the callback only. Usage examples are read
> back one at a time through `Root_Command.Example_Count` / `Example_At`;
> `Root_Command.Get_Examples` and the public `Example_Vector` are gone (A8,
> `llr_12_help.18` / `.27`).

---

## 6. Execution Lifecycle & Hooks

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Command handlers** — `Handler_Procedure` / `Command_Handler` invoked with `Execution_Context`. | Implemented | `FUNC-CMD-009`, `Aclida.CLI.Execution` |
| **Pre-run / post-run hooks** — legacy binary hook model, still supported. | Implemented | `FUNC-CMD-004`, `Set_Handler` engine hooks |
| **Middleware chain** — `Next`-callback pattern for cross-cutting concerns. | Implemented | `FUNC-CMD-005`, `Aclida.CLI.Execution` |
| **Named hook points** — `On_Initialize`, `On_Pre_Parse`, `On_Post_Parse`, `On_Validation_Success`, `On_Validation_Failure`, `On_Command_Not_Found`, `On_Parse_Error`, `On_Pre_Handler`, `On_Post_Handler`, `On_Finalize`. | Implemented | `FUNC-HOOK-003`, `FUNC-HOOK-001..007`, `Aclida.CLI.Hooks` |
| **Hook result propagation** — `Hook_Continue`, `Hook_Short_Circuit`, `Hook_Error`. | Implemented | `FUNC-HOOK-004` |
| **Scope-limited hook context** — key/value store cleared between hook points. | Implemented | `FUNC-HOOK-004`, `Hook_Context` |
| **Deterministic hook ordering** — priority + registration order; global before per-command at same priority. | Implemented | `FUNC-HOOK-007` |
| **Hook point descriptors** — lifecycle/event/guaranteed categories with defined short-circuit semantics. | Implemented | `FUNC-HOOK-007`, `Hook_Point_Descriptor` |
| **Execution phase tracking** — `Phase_Initialize` → `Phase_Pre_Parse` → `Phase_Post_Parse` → `Phase_Validation_Success/Failure` → `Phase_Prerequisites` → `Phase_Pre_Hooks` → `Phase_Middleware` → `Phase_Handler` → `Phase_Post_Hooks` → `Phase_Finalize`; while a failure is recorded the phase is `Phase_Error`, which takes precedence over the lifecycle phase. | Implemented | `Aclida.CLI.Context.Execution_Phase` |
| **Declared hook-rejection exit status** — a hook rejection ends the run with 4 (`Exit_Hook_Rejected`) under the plain styles and 78 (`EX_CONFIG`) under `Style_Sysexits`; the `Error` message is printed at the parse/validation points. | Implemented | `llr_3_hooks.14` |
| **Exit-code constants** — `Exit_Success`, `Exit_Failure`, `Exit_Usage_Error`, `Exit_Internal`. | Implemented | `Aclida.Defaults`, `Aclida.CLI.OS.Arguments` |

> **Discriminated outcome migration (W2-RI/W2-RI2, Track 2 A7 N1/N6 + A21).**
> `Aclida.CLI.Prerequisites.Evaluation_Result` is now discriminated on
> `Satisfied`: a satisfied result has no failure index and no failure
> message.  Read the failure fields through `Failed_Index_Of (Result)` and
> `Error_Message_Of (Result)`, whose precondition is `not Is_Satisfied
> (Result)`; use `Is_Satisfied` instead of the removed `Result.Satisfied`
> component.  `Aclida.CLI.Execution.Execution_Result` is discriminated on
> `Status`: `Error_Msg` exists only on failure statuses and the exit code
> is a component of the variant part, present exactly for the code-bearing
> statuses (success and the prerequisite / middleware / handler / pre- and
> post-hook errors).  Whether a result carries an exit code is a function
> of `Status` alone (`Has_Exit_Code`), so the type cannot represent a
> code-bearing status without a code or a non-code status with one.
> Replace `Result.Error_Msg` with `Error_Message_Of (Result)` and read the
> code with `Exit_Code_Of (Result)` (check `Has_Exit_Code` first); the
> no-handler and hook-rejection statuses carry no code, because
> `Root_Command` decides their process exit code.  Every observable exit
> code is unchanged.  `Prerequisites_Equal`
> now compares the full payload, so `Contains` / `Find` on
> `Prerequisite_Vector` distinguish entries that previously compared equal
> (two file paths).  The hook registry is private (KI-048 P7e-4a): `Hook_Vector`
> has no public equality or lookup.

---

## 7. Shell Completion

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Built-in completion subcommand** — `app completion bash\|zsh\|fish\|powershell`. | Implemented | `FUNC-SHELL-001`, `FUNC-SHELL-004` |
| **Runtime `__complete` subcommand** — hidden subcommand used by generated scripts. | Implemented | `FUNC-SHELL-005` |
| **Completion scripts for Bash, Zsh, Fish, PowerShell** — generated from the command model. | Implemented | `FUNC-SHELL-001`, `Aclida.CLI.Completion.Shells.*` |
| **Custom completion providers** — callback `Completion_Provider_Access` per argument. | Implemented | `FUNC-SHELL-006`, `Set_Completion_Provider` |
| **Value hints** — `File_Path`, `Dir_Path`, `Username`, `Hostname`, `Url`, `Command_Name`, `Environment`. | Implemented | `FUNC-SHELL-007`, `Set_Value_Hint` |
| **Completion directives** — `No_Space`, `No_File_Completion`, `Keep_Order`, `File_Completion`, `Dir_Completion`. | Implemented | `FUNC-SHELL-008`, `Completion_Directive` |
| **Description-aware completions** — description shown by Zsh/Fish. | Implemented | `FUNC-SHELL-010`, `Completion_Item` |
| **Disable completion** — `Disable_Completion` removes built-in completion subcommands. | Implemented | `Root_Command.Disable_Completion` |

---

## 8. Value Sources, Environment Variables & Configuration

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Environment-variable binding for options/arguments** — `Set_Env_Name`, derived names from `Set_Env_Prefix`. | Implemented | `FUNC-SHELL-002`, `FUNC-SHELL-002-B`, `Aclida.CLI.Environment` |
| **Explicit vs. derived env names** — `Env_Is_Explicit` discriminator. | Implemented | `FUNC-SHELL-002-B`, `Is_Env_Explicit` |
| **Value-source tracking** — records whether a value came from CLI, env, default, config provider, or is unset. | Implemented | `FUNC-SHELL-002-C`, `Value_Source`, `Get_Value_Source` |
| **Configuration-provider slot** — value-provider precedence in the source chain. | Implemented | `FUNC-SHELL-003`, `FUNC-SHELL-003-B, C, D, E, F` |
| **Pluggable value providers** — implement `Value_Provider` (`Name` + `Lookup`), `Lookup_Result` states (`Found`, `Absent`, `Skipped`, `Failed`). | Implemented | `FUNC-SHELL-003`, `ADR-0017`, `Aclida.CLI.Value_Providers` |
| **Register value providers** — `Register_Value_Provider` on root command. | Implemented | `FUNC-SHELL-003-B`, `Root_Command.Register_Value_Provider` |
| **Sensitive value redaction** — hides values in errors, logs, completion output. | Implemented | `FUNC-SHELL-002-G`, `Set_Sensitive`, `Is_Sensitive` |
| **Allow empty env values** — opt-in to treat empty env var as a valid value. | Implemented | `FUNC-SHELL-002-F`, `Set_Allow_Empty_Env` |
| **Standalone environment variables** — typed env entities independent of CLI options (`Environment_Variable` root type). | Implemented | `FUNC-ENV-002`, `Add_Environment_Variable`, `Get_Env_Entity_Count` |
| **Command-scoped standalone environment variables** — declare an entity on a sub-command; read, defaulted, validated and documented on that command and its descendants (`Inheritable => False`: the command only). | Implemented | `FUNC-ENV-014`, ADR-0032, `Add_Environment_Variable (Root, Command_Id, Var, Inheritable)` |
| **Project-wide defaults & constants** — terminal width, exit codes, and the framework default constants that seed the per-root records. | Implemented | `FUNC-CONF-001..052`, `Aclida.Defaults` |
| **Per-root help layout, help styles and suggestion policy** — `Set_Help_Layout` / `Set_Help_Styles` / `Set_Suggestion_Policy` on `Root_Command`, snapshotted into the Help IR; framework wording replaced through the translation seam and `Compose_Identity`. | Implemented | `FUNC-CONF-*`, ADR-0037, `Aclida.CLI.Help`, `Aclida.CLI.Suggestions`, `Aclida.CLI.I18n` |
| **Alire-generated compile-time bounds** — `Aclida_Cli_Config` capacity limits. | Implemented | `FUNC-CONF-*`, `Aclida_Cli_Config` |

### Migration notes (config-v2)

> **config-v2 (pre-release, breaking).** `Aclida.Defaults.Config`,
> `Defaults_Configuration`, `String_Default_Func`, `Defaults_Category` and the
> `*_Default` string functions are removed.
> * *Help titles, usage prefix/tags, annotation labels, built-in flag
>   descriptions, error texts* → install a translation function
>   (`Root.Set_Translation_Function`) that maps the published msgid (see the
>   i18n message inventory) to your text and delegates everything else to
>   `Aclida.CLI.I18n.Compose_Identity`.
> * *`Config.Indent` / `Definition_List_Gap` / `Width_Cap_Percent`* →
>   `Root.Set_Help_Layout (App, (Indent => …, Column_Gap => …, Left_Column_Cap_Percent => …))`.
> * *`Config.Max_Levenshtein_Distance` / `Max_Suggestions`* →
>   `Root.Set_Suggestion_Policy (App, (Max_Distance => …, Max_Count => …))`.
> * *`Config.Terminal_Width`* → `Aclida.Defaults.Terminal_Width`.
> * *`Config.Max_String_Length`* → Alire configuration variable
>   `aclida_cli.Max_Suggestion_Input_Length`.
> * *`Aclida.Defaults.Help_Styles` / `Help_Styles_Configuration` /
>   `Default_Help_Styles`* → `Aclida.CLI.Help.Help_Styles` /
>   `Aclida.CLI.Help.Default_Help_Styles`, set per application with
>   `Root.Set_Help_Styles (App, Styles)`. The error fields (`Error_Message`,
>   `Argument_Name`, `Suggestion_Valid`) → `Aclida.CLI.Errors.Error_Styles`,
>   passed to `Format_Error_Color (Error, Styles)`. `Error_Hint`,
>   `Suggestion_Invalid`, `Example_Code`, `Hyperlink` → no replacement; they
>   were never read (styled examples: a section renderer, ADR-0036).
> * *`Option_Width`, `Max_Error_Length`, `Max_Substitutions`,
>   `Max_Completion_Items`, `Builtin_Help_Long`, `Builtin_Version_Long`* → no
>   replacement; they never had an effect.

---

## 9. Error Handling, Diagnostics & Suggestions

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Aggregate validation results** — collect all validation errors, not just the first. | Implemented | `FUNC-VAL-005`, `Aggregate_Result` |
| **Contextual error messages** — command/argument identity, actionable suggestions. | Implemented | `FUNC-VAL-005`, `Aclida.Errors`, `Aclida.CLI.Errors` |
| **Typo suggestions** — Levenshtein distance 2–3 for commands and options. | Implemented | `FUNC-VAL-004`, `Aclida.CLI.Suggestions` |
| **Unknown parameter collection** — `Mode_Collector` stores unregistered tokens for custom handling. | Implemented | `FUNC-PARSE-007`, `Unknown_Parameter_Vector` |
| **Parse error reporting** — token index and message in `Parse_Result`. | Implemented | `Aclida.CLI.Parsing.Parser` |
| **Early-exit detection** — testable helper `Should_Early_Exit` for `--help`/`--version`. | Implemented | `Root_Command.Should_Early_Exit` |

> **Help-hint removal (Track 2 A30).** `Errors.With_Help_Hint` and the
> `CLI_Error.Show_Help_Hint` field are removed: the error formatter never
> wrote a “Use --help” hint, so the toggle was a no-op. Replace calls to
> `With_Help_Hint (E, B)` with `E`; drop record components naming
> `Show_Help_Hint`.

---

## 10. SPARK, Safety & Quality Attributes

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **SPARK verification ladder** — AoRTE (SPARK Silver) on `libs/cli`, Gold on designated core units, lexer first; `libs/cli` does not pass GNATprove yet (KI-039). | Ongoing | `ADR-0003`, `NFR-SPARK-*` |
| **Bounded SPARK formal containers** — `SPARK.Containers.Formal.Vectors`, `Formal.Unbounded_Vectors`, `Formal.Ordered_Maps`. | Implemented | Source specs with `SPARK_Mode` |
| **183 parser proof obligations verified** — reported in `Aclida.CLI.Parsing.Parser`. | Implemented | Parser spec header |
| **77 lexer proof obligations verified** — reported in project knowledge base. | Implemented | `ADR-0003` |
| **No exceptions for control flow** — `Aclida.Results` pattern used throughout. | Implemented | `ADR-0010`, anti-pattern list |
| **Bounded capacities** — compile-time limits via `Aclida_Cli_Config` (max commands, options, aliases, etc.). | Implemented | `Aclida_Cli_Config` |
| **Generic string abstraction** — `String_Type` from `anystrings` crate; backend selectable (`standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`). | Implemented | `ADR-0006`, `String_Types` |
| **Backend-portable public APIs** — no `String` overloads that shadow `String_Type`. | Implemented | `ADR-0006`, `AGENTS.md` conventions |

---

## 11. Extensibility & Customization

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **Custom completion providers** — see §7. | Implemented | `FUNC-SHELL-006` |
| **Pluggable value providers** — see §8. | Implemented | `FUNC-SHELL-003`, `ADR-0017` |
| **Per-section help renderers** — see §5. | Implemented | `FUNC-HELP-004` |
| **Hook system for lifecycle interception** — see §6. | Implemented | `FUNC-HOOK-*` |
| **Custom validators** — see §4. | Implemented | `FUNC-VAL-002` |
| **Custom metadata on root command** — see §1. | Implemented | `Set_Metadata` |
| **Declarative options format config** — see §5. | Implemented | `FUNC-HELP-004` |
| **Conflict resolution strategy plug point** — see §3. | Implemented | `FUNC-PARSE-005` |

---

## 12. Planned / Draft Features

These are tracked in requirements but are not yet fully implemented or wired into the active `Run()` pipeline.

| Feature | Status | Requirements / Source |
|---------|--------|----------------------|
| **SPARK-compatible hook state redesign** — functional state threading, provable `Next` callback replacement. | Draft | `FUNC-HOOK-005` |
| **Terminal layout, prompts, progress** — `aclida_layout`, prompts, progress bars and spinners (roadmap tier 4, pending). | Future | `existing/frameworks-analysis/roadmap.json` (local) |

---

## 13. Example Applications

The `libs/cli/examples/` directory demonstrates most of the above features:

| Example | Demonstrates |
|---------|--------------|
| `hello_world` | Root command, `Run()`, built-in help/version. |
| `flags_demo` | Boolean flags, negatable flags (`--[no-]verbose`). |
| `options_demo` | Typed options, port ranges, enum representations, option validation. |
| `positional_args_demo` | Positional arguments, arity. |
| `subcommands_app` | Subcommands, handlers, `Execution_Context`. |
| `validation_app` | `Constrained.Integers`, `Constrained.Enumerations`, `Validation_Result`. |
| `constrained_strings_demo` | `Constrained.Strings`, built-in string constraints, custom validators, relationship helpers. |
| `help_demo` | Section ordering, hiding, custom renderers, category priority. |
| `help_styles_demo` | Help formatting scenarios. |
| `git_like_app` | Deep command hierarchies, positional args, global flags. |
| `package_manager_app` | Global + subcommand options, JSON output. |
| `completion_demo` | `Value_Hint`, `Completion_Provider`, shell completion. |
| `defaults_demo` | `Aclida.Defaults`, per-root layout and suggestion policy, translation callback, compile-time bounds. |
| `env_vars`, `env_mapping` | Environment variable binding. |
| `value-provider-dotenv` | Pluggable value providers, `.env` backend, redaction. |
| `prerequisites` | Declarative command prerequisites. |
| `relationships_demo` | Typed constraint relationships. |
| `hook_points`, `telemetry_hook` | Hook registration and lifecycle interception. |
| `advanced_parsing` | Captured-handle pattern. |
| `ls_like` | Direct-mode / positional-only command. |
| `showcase_app` | Multiple features combined. |

---

## 14. Notable Architecture Decisions

Relevant ADRs that shape the feature set:

- **ADR-0002** — Applicative pattern (superseded tombstone: never built; see ADR-0007, ADR-0013).
- **ADR-0003** — SPARK verification ladder: AoRTE on `libs/cli`, Gold on designated core units.
- **ADR-0006** — Generic string abstraction (`String_Type` mandate).
- **ADR-0007** — Separate lexer/parser architecture.
- **ADR-0008** — Vaton integration for numeric conversion.
- **ADR-0009** — Generic type system for constrained value types.
- **ADR-0010** — Functional result types (`Aclida.Results`).
- **ADR-0011** — Polymorphic argument type hierarchy.
- **ADR-0012** — POSIX short-option syntax compliance.
- **ADR-0013** — Root command entry-point pattern.
- **ADR-0014** — Shell completion architecture.
- **ADR-0015** — Ban name and index lookups in handlers (captured-handle pattern).
- **ADR-0016** — Discriminated terminal-width configuration with auto-detection.
- **ADR-0017** — Pluggable value providers instead of bundled config parsers.
- **ADR-0018** — `String_Type` return for user-value getters.

---

## 15. Summary

Aclida.CLI currently provides a mature, type-safe, SPARK-oriented CLI foundation for Ada: hierarchical commands, POSIX/GNU parsing, typed constrained arguments, rich validation, customizable help, shell completion, environment-variable and pluggable-provider value sourcing, and a structured hook lifecycle.  Man-page and Markdown output come from the external `aclida-doc` tool; the `aclida_style` and `aclida_reflow` companion crates are implemented, and `aclida_layout`, prompts and progress remain future work (roadmap tier 4).
