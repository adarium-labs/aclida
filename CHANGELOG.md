# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed
- API: `Root_Command` is no longer tagged (ADR-0044 § 1): a root has no class-wide view, cannot be extended with new components and cannot be called in
  prefixed notation; deriving from `Root_Command` is outside the supported API. `Root_Command_Access` designates
  `Root_Command`. Call its operations qualified by the package.
- API: `Aclida.CLI.Parsing.Lexer.Is_Option_Char` is removed and `Is_Whitespace` is private to the lexer: residues of the
  anystrings character type (ADR-0045), with no caller.
- API: a short option name is one Unicode code point of General_Category `Lu`, `Ll`, `Lt`, `Lm`, `Lo` or `Nd`
  (letters and decimal digits, UCD 18.0.0), so `-é` is valid. The short-name parameters and fields use the types of
  the new package `Aclida.CLI.Short_Names` (`Short_Name`; `Optional_Short_Name`, whose sentinel `No_Short` means no
  short name) instead of `Character_Type`.
- Parsing: the other characters are refused as short names, among them `-@`, `-=`, `-+`, `-#`, `-!` and `-?`.
- Help: the `-?` fallback is removed. When a visible declaration already uses `-h`, the built-in help is `--help`
  only, as `-V` already is. `Aclida.CLI.Commands.Root_Command.Create_Help_Flag_Fallback` is removed.
- Command IR JSON: a non-ASCII short name is written as a `\uXXXX` escape, so the dump stays pure ASCII.
- API: the terminal stack (`aclida_terminal`, `style`, `reflow`, `layout`) carries text as `Aclida.UTF_8.UTF_8_String`
  and no longer depends on anystrings (ADR-0045). The `layout` crate drops its anystrings dependency.
- API: `Aclida.Terminal.Terminal_Buffer` is private (ADR-0045 section 3): read its text with `Text`, its spans with
  `Span_Count` and `Span_At`, and use `Empty_Buffer` for the empty buffer.
- API: `Aclida.Terminal.Style_Span` offsets (`Start_Offset`, `Length`) count code points, 1-based (ADR-0019), in
  every operation that builds a buffer (`Styled`, `Concat`, `Indent`).
- API: `Aclida.Terminal.Repeat_Plain` takes `C : UTF_8_String` that holds exactly one code point
  (`Repeat_Plain ("-", 3)`), instead of a `Character_Type`.
- API: `Aclida.Terminal.Render_To_String_Type` is renamed `Render_To_Text` and returns `UTF_8_String`.
- API: `Aclida.Style.Hyperlink_Result` is private: use `Is_Ok`, `Get_Value` (precondition `Is_Ok`) and `Get_Error`
  (precondition `not Is_Ok`), not the former `Aclida.Results` instance over `String_Type`.
- API: `Aclida.Reflow.Wrap_Options` is private: build it with `Make_Wrap_Options` (defaults as in
  `Default_Wrap_Options`) and read it with the accessors `Width`, `Initial_Indent`, `Subsequent_Indent`, `Tab_Width`,
  `Break_On_Hyphens`, `Preserve_Ansi`, `Ambiguous_Wide` and `Long_Word_Policy`.
- API: `Aclida.Reflow.Default_Ellipsis` is the single character U+2026 (`…`), with no `...` fallback.
- API: a text argument of the `UTF_8_String` API that has high bounds is rebased to a lower bound of 1 before it is
  returned or concatenated (`Aclida.Style`, `Aclida.Terminal`, `Aclida.Reflow`): results always start at index 1.
- API: the stored values of `Aclida.CLI.Command.Options.Extended_Option` (component `Values`) have the type
  `Stored_Value_Vector`, a bounded vector of `Option_Values.Stored_Value`, a type of the package
  `Aclida.CLI.Command.Options.Option_Values` nested in `Aclida.CLI.Command.Options`. A stored value keeps its text and
  the octets it was received as: read them with `Option_Values.Text` and `Option_Values.Raw`, build one with
  `Option_Values.Make (Text, Raw)`. `Get_Value_At` and `Get_Option_Chain` still return the text.
- API: `Aclida.CLI.Context.Record_Occurrence` and `Aclida.CLI.Command.Options.Make_Occurrence` take the new parameter
  `Raw : String`, the octets the value token was received as (ADR-0045 §4). `Add_Value` keeps its signature; it stores
  the UTF-8 of its text as the raw value.
- `Get_Raw_Value` and `Get_Raw_Values` return, for an argument value, the octets the argument received for that
  value (ADR-0045 §4, provenance rule): a non-ASCII prefix before the value, each field of a split value (empty
  fields included) and an argument that a shortcut expansion passes through keep their octets. Before, those cases
  returned the UTF-8 of the text. A literal token of a shortcut expansion has the UTF-8 of its text.
- API: the explicit-argv overloads of `Aclida.CLI.Commands.Root_Command.Run` take an
  `Aclida.CLI.Native_Vectors.Vector` (the native octets of each argument, no UTF-8 predicate) instead of an
  `Aclida.Containers.String_Vectors.Vector`. They read the octets with the same ingress as the process command line:
  the text value replaces each ill-formed sequence with U+FFFD. `Get_Raw_Value` returns the raw value (rule:
  ADR-0045 §4). An argument above the ingress limit rejects the run
  before parsing (usage exit code, message `argument value exceeds the length limit`). Callers build the vector with
  `Native_Vectors.Append (Argv, "token")`.
- API: `Aclida.CLI.Native_Vectors.Vector` is a private SPARK type (it was an instance of the indefinite vectors).
  `Empty_Vector` is now a function, and cursors, `for ... of` loops and indexing `V (I)` are no longer available: use
  `Length`, `Element` and `Append`.
- API: `Add_Value_From_Ingress` has a weaker class-wide precondition: the raw octets only have to fit the ingress limit.
  The raw octets no longer have to equal the well-formed text, because a translated alias (`yes` for `true`) has other
  octets than its text.
- API: an environment variable whose value is above the ingress limit has the new `Env_Source` value `Oversized`
  (`Aclida.CLI.Environment`): it is present, and its text is not available.
- API: `Aclida.CLI.Environment.Read` is a volatile function (`Volatile_Function`), because the process environment
  changes asynchronously (`Aclida.OS_State`). SPARK callers may call it only where a volatile function is allowed.
- API: `Aclida.CLI.Environment.Derive_Env_Name`, `Decode_Multi_Value` and `Resolve_Effective_Name` have a precondition
  that bounds the length of their inputs, so that the length arithmetic does not overflow. SPARK callers must prove it.
- API: the typed generics `Aclida.CLI.Types.Constrained.Strings`, `Enumerations`, `Integers`, `Modular`, `Floats`,
  `Fixed_Point`, `Booleans` and `Boolean_Forms` take their text as `Aclida.UTF_8.UTF_8_String` (ADR-0045): names,
  descriptions, defaults, aliases and representations. A string literal is passed as is, without `To_String_Type`.
  `Get_Raw_Value` returns the octets the argument received, as `String`. String length bounds count code points.
- API: `Strings.Value_Vector` is read with `Element` and `First_Element` and extended with `Append`, on
  `UTF_8_String`. `Text_At`, `First_Text` and `Append_Text` leave the facade, and `From_Array` is removed: a list of
  default values is built with the `&` operator, as in `Empty_Vector & "*.tmp" & "*.bak"` (`use type` on
  `Value_Vector` makes the operator visible).
- API: `Enumerations.Configure_Representation` takes `Separator` as a `UTF_8_String` of exactly one code point, which
  replaces the underscores of a derived representation. The default is `"-"`; `"·"` is accepted, and a string of two
  code points fails the precondition.
- Build: the library crates require GNAT 16 with GNATprove 16.1.0 and SPARKlib
  16.1.0 (`gnat_native 16.1.0` validated; the GNAT 15 floor is withdrawn).
  The tracer and the i18n extractor keep their GNAT 15 pins, because
  `libgpr2` 26 declares `gnat < 16` on the Alire index.
- Build: the library manifests pin GNATprove to exactly 16.1.0
  (`gnatprove = "=16.1.0"`), so proof results do not drift with the Alire index.
- Build: the help builder uses the SPARKlib 16 formal-vector `Reference (V, I)`
  API.
- Build: the termicap sibling pin moves to `a5401a2` (termicap 1.0.1 plus the
  GNAT 16 commits; not yet published).
- API: the parsing token type and the AST nodes `Unknown_Parameter`, `Parsed_Option`, `Parsed_Flag` and
  `Parsed_Argument` keep their text in a private carrier, read as UTF-8 with `Get_Value`. `Option_Def` is private
  too, with three accessors. The lexer and parser profiles use `UTF_8_String`.
- API: the i18n functions (`Tr`, `Tr_Template`, `Tr_Plural` and the `Tr_Text*` family), `App_Text` and
  `Localized_Message` take and return `UTF_8_String`, and so do the locales of `Root_Command.Set_Locale` and
  `Get_Locale`. `Translation_Request` and `Translated_Text` are private: build a request with `Make_Request`,
  `Add_Param` and `Set_Param`, and read it through its accessors.
- API: `Types.Validation_Failure` takes a `UTF_8_String` message, with no new precondition.
- API: error values are private: `Substitution` (built with `Make_Sub`, read with `Placeholder` and `Value`),
  `CLI_Error` (read with `Provided_Value`, `Expected`, `Got` and `Custom_Message`) and the suggestion type, whose
  capacity is 3. The `Format_*` functions return UTF-8.
- API: diagnostics: `Highlight` is private (read with `Get_Text` and `Get_Role`). `String_List` is UTF-8, and rendering
  writes the bytes unchanged, without conversion to wide strings.
- API: `Arguments.Set_Optional_Value` and `Set_Delimiters` have a public precondition. New public overloads
  `Has_Delimiters (Option'Class)` and `Implicit_Count (Option'Class)` (A-U5c-12, A-U5c-13).

### Added
- `Root_Command` is `limited`: a root cannot be copied. New life cycle (ADR-0044 § 1): `Is_Live`, `Is_Reclaimed`,
  `Identity`, the private type `Command_Handle` with `Owns (Root, Handle)`, `Initialize (Root, Name, Main, Description)`
  and the total `Destroy`. `Initialize` issues one identity per life, strictly greater than any earlier one, so a root
  never accepts a handle of its previous life or of another root. A root from `New_Root_Command` is live and not
  reclaimed, and can be destroyed and initialized again. `Destroy` frees what the root allocated (its registry, its
  execution engine, its argument arena, the built-in flags and the captured arguments of the built-in sub-commands) and
  forgets what the application registered: the arguments, value and shortcut providers, translators, shell backends and
  constraint trees stay valid and are never freed. It also detaches the process-wide state that references the root (the
  current root, the translation seam the root installed, the data of its last run, including the diagnostics it reported);
  destroying a root keeps the seam of another root and the seam the application installed with `I18n.Activate`. Destroy of a root that is not live changes nothing.
- `Root_Command.Has_Shortcut_Command_Capacity (Root : Root_Command)`: the object form of the capacity predicate, used
  by the precondition of the object form of `Register_Builtin_Shortcut_Command`, whose root formal is now named `Root`
  (it was `Self`); the access-based overload gives the same answer for `Root.all`.
- `Root_Command.Add_Shortcut` (and its access-based overload): adds or replaces a shortcut on a shortcut provider. It
  refuses, before any mutation or save, a token that equals a sub-command name or alias of the root, or a token of
  another provider registered on it, with a failure that names the colliding token. The built-in `shortcut add` goes
  through it. A provider's `Add` remains the storage primitive used to seed a provider before registration.
- The built-in `shortcut add <token> [--] <expansion…>` accepts an optional `--` after the token: the words after it
  form the expansion, option-like words included, and the `--` is not stored (`shortcut add ci -- commit --amend -x`).
  A line without an expansion fails with a diagnostic that gives this form (KI-050).
- The former option API keeps the raw value of each value: `Get_Raw_Value (Opt)` and `Get_Raw_Value_At (Opt, Index)`
  on `Extended_Option` (the octets received, ADR-0045 §4; the UTF-8 of the default when no value is stored),
  `Get_Raw_Value (Result)` on the `Option_Result` of the execution context (the octets of the recorded occurrence).
- AI use policy (`AI_POLICY.md`): AI-assisted contributions are allowed and declared in the pull request; commits
  carry no AI trailer.
- Initial project structure
- Documentation framework (StrictDoc, MADR, arc42, Diátaxis)
- Requirements specification
- Architecture Decision Records
- User guide structure
- Core CLI parsing: lexer, parser and AST (Phase 1 of the draft release section)
- Command definition API
- Argument and option handling (captured handles, ADR-0011, ADR-0015)
- Help generation, including the auto-generated `--help` and `--version`
- Error messages with suggestions (`Aclida.CLI.Errors`, typo suggestions)
- Built-in `help` and `version` sub-commands are registered only on a root
  that declares a sub-command of its own, matching clap/cobra/commander.js
- Per-command built-in `--help` definitions on every Run, with stable help and
  version flag handles and a per-level resolved spelling
- Per-crate toolchain policy (`tools/toolchain.expected`, KI-042); the whole
  library family is validated on GNAT 16.1.0
- `tools/stack_limit.sh` raises the stack limit inside the scripts (KI-037)
- Captured option, flag and positional handles expose `State` (`Absent`, `Bare`,
  `Empty`, `Given`, `Aclida.CLI.Value_State`): the state of the counted command-line
  occurrence, the last under `Last_Wins`, the first under `Repeatable` (ADR-0043).
  Flags report `Absent` or `Given`; positionals never report `Bare`.
- An optional-value option may declare no implicit value (`Implicit_Values => No_Implicit_Values`): a bare occurrence
  is counted, binds no value, satisfies `Required` and blocks the lower sources (ADR-0043 D16).
- Typed Boolean positional arguments and options: `Aclida.CLI.Types.Constrained.Booleans.Create_Argument` and
  `Create_Option` return a captured handle whose value is read as `Standard.Boolean`. Accepted spellings are `true` and
  `false` always, plus the `1`/`0`, `yes`/`no` and `on`/`off` pairs, each pair disableable per declaration through
  `Enable_Numeric`, `Enable_Yes_No` and `Enable_On_Off`; registered aliases (`Add_Alias_For`) apply to every declaration
  of the instantiation. Help, completion and `acceptedValues` list `true`, `false` and the enabled pairs; the rejection
  diagnostic lists the registered aliases too.
- New public opt-in generic child `Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms`, instantiated through an
  instance of `Enumerations` (`Bool_Enums.Boolean_Forms (False_Value => ..., True_Value => ...)`). It provides the
  Boolean-shaped argument and option factories over any two-literal enumeration and is what `Booleans` instantiates.
- `Aclida.CLI.Identities` and `Aclida.CLI.Argument_Arena` (KI-051 K2, ADR-0044 § 2–4), proved SPARK units, not yet
  used by the root: an issuer of root identities that are never reused (exhaustion is a precondition; the instance
  of the generic `Aclida.CLI.Generic_Identities`, whose state no other unit can reach and whose limit must be
  known at compile time and at least 1: any other actual does not compile), and an owning
  table of argument objects that grows from 4 slots by doubling up to `MAX_ARGUMENTS` (crate configuration
  `Max_Arguments`, default 256), with a descriptor and the parsed value state per slot (flag, integer, enumeration
  position, string; one value list per slot) and a public `Owns` test of a slot reference. `Open` takes a fresh
  identity from the issuer itself, so a reference of another arena or of an earlier life is never owned. Every
  precondition a
  caller can break raises `Assertion_Error` with its own message constant under `-gnata`.
- New public package `Aclida.OS_State` (`libs/common`): two abstract states, `Environment_State` (external, asynchronous
  writers) and `Argument_State` (external, asynchronous readers). It has no operation.
- `Aclida.CLI.Arguments.Store_Environment_Ingress` is a public procedure, not a primitive operation. It stores the value
  of an `Environment_Variable'Class` from its text and its raw octets, and sets its `Outcome` (`Validation_Result`).
- `Add_Value_From_Ingress` of `Argument` and of `Environment_Variable` is public, with a postcondition: when the text
  fits the ingress limit, the outcome is `Ok`.
- The typed argument and option families (integers, modular, floats, fixed-point, enumerations, Booleans and strings)
  have `Get_Raw_Value`, `Get_Raw_Value_At` and `Get_Raw_Values`: the octets the value was received as, one element per
  value.
- API: `Aclida.CLI.Command.Get_Error_Name` returns the unknown command name byte for byte, in UTF-8. It is empty
  outside `Resolution_Unknown_Cmd`; `Unknown_Command_Name` is private (A-U5b-15).
- API: `Aclida.CLI.Parsing.AST.Make_Unknown` builds an unknown parameter node. The i18n call sites gain `To_Param`,
  `Param_Value` and `Param_Array` for translation parameters.

### Changed
- The documentation is licensed under the same licence as the code, Apache-2.0 WITH LLVM-exception; only the
  vendored portions listed in `NOTICE.md` keep Apache-2.0 OR CC-BY-4.0 (or MIT for `tools/ste_lint/`).
- Contributions are signed off under the Developer Certificate of Origin 1.1 (`DCO`), not a Contributor License
  Agreement. Every commit carries a `Signed-off-by` line (`git commit -s`); pull requests are checked by the `DCO`
  workflow (`tools/ci/check_dco.sh`). See CONTRIBUTING.md.
- `Set_Exit_Code_Style` (`Command` and `Root_Command`, root and sub-command forms) takes a caller-proved
  precondition, `Can_Set_Exit_Code_Style`: the table that results must fit in `Max_Exit_Codes` (the explicit entries
  kept plus the codes of the bundle that no explicit entry declares). `Can_Set_Exit_Code_Style` is added on both
  packages. The lower bound of the `Max_Exit_Codes` configuration variable is 15 (it was 1), the size of the sysexits
  bundle; the default stays 24 (KI-051 K1b, `llr_7_exit_codes.6`).
- The `umwi` sibling is pinned at 20ffbd5 (2026-11-28): dual licensed LGPL-3.0-or-later OR Apache-2.0 (8033181), with
  the Unicode 18.0.0 tables (UCD 18.0.0, 20ffbd5). Width results of the terminal crates follow those tables.
- The pending translator records are written without a handler on a normal return: a failure of that write now
  propagates out of the run instead of being dropped. On an exceptional exit the write stays protected and the original
  exception still leaves the run (KI-048 P7e-15b, `llr_7_exit_codes.20`).
- A sub-command no longer answers `--version` / `-V` with the application version. Below the root, the two spellings bind
  to a user declaration visible at that level (inheritance included); with none, they are unknown options (KI-048 D-h,
  `llr_1_cmd.58`, `llr_8_parse.15`, `llr_8_parse.40`). `app --version sub` still prints the version.
- A condition on a value with neither a forbidden nor a missing argument reads `error: when '--age' < '18', the command
  line is not allowed` (it read `the combination of '--age' is not allowed`, with a note `condition of the rule`). The
  condition is shown in the message; the value is the primary span (KI-048 P7e-11, `llr_15_diagnostics.7`).
- The hook registry is closed (KI-048 P7e-4a): `Hook_Vector` has a fixed capacity of `Max_Total_Hooks`, and its entries
  are built only by the `Register_*_In_Vector` subprograms from a non-null hook. The registry dump reads
  `Hook_Summary_At` (scalars only). The hook-point and registration behaviour is unchanged.
- An empty translation is not a translation: when the installed translation callback returns `""`, every framework
  message (help, errors, hook messages) falls back to its default text, where it previously rendered empty. This holds
  for `Tr`, `Tr_Template`, `Tr_Text`, `Tr_Plural` and `Tr_Text_Plural` (llr_16_i18n.3).
- Application-defined condition and effect `Describe` overrides now build a `Description` with operation-specific constructors; compose children with `Negate`, `Conjoin`, `Disjoin`. The command IR JSON format is unchanged.
- An option or flag whose long name is made only of dashes (`"---"`) is refused at declaration, with or without a short
  name: `Create_Option`, `Create_Optional_Value_Option` (every typed family) and `New_Flag` fail their precondition.
  A long name with a character after its dashes (`"--x"`) is still accepted. The check is one predicate,
  `Aclida.CLI.Arguments.Is_Declarable_Option_Name`, shared by every factory.
- `Aclida.CLI.Arguments.Set_Name` takes the subtype `Declarable_Name`: a name made only of dashes is refused after
  declaration too, for every argument kind (positional, environment variable, selector, option). An empty name stays
  allowed (short-only options). Declared names keep the contract that the factories enforce.
- The command registry is a tree by construction. `Initialize_Root` empties a registry and creates its single root (ID 1);
  `Add_Subcommand` is the only operation that attaches a command, and `Update_Command` keeps the stored parent, subcommands
  and root status of the command it replaces. `Add_Command` and `Set_Parent` are removed from the public API; a registry
  is built from `Initialize_Root` and `Add_Subcommand`.
- `Aclida.CLI.Command.Command` is a private type. Its fields are read through accessors (`Get_Name`,
  `Get_Option_Definition`, `Option_Definition_Count`, `Get_Unknown_Mode`, `Get_Collected_Warning`, ...) and written
  through setters (`Set_Unknown_Mode`, `Set_Collected_Warning`, `Replace_Option_Definition`). The topology (`Subcommands`,
  `Is_Root`) has no setter: the registry decides it.
- The parent of a command is stored in the registry: `Get_Parent (Cmd : Command)` is removed. Use
  `Get_Parent_Command (Registry, Id)`. `Is_Tree` (ghost) states the tree invariant that the registry operations keep.
- `Aclida.CLI.Command.Serialization.Add_Dump_Arg` and `Add_Dump_Hook` take a `Status : out Feed_Result` (`Aclida.Results`
  of `Boolean` and `String_Error`). An owner that is neither `No_Command` nor a command of the tree the dump walks
  (`Root_Id` and its descendants) is refused, the failure names it, and nothing is added. The walk no longer checks the
  registry bound on each step (`Command_Path`), and a path stops at the dump's root.
- `Aclida.CLI.Command.Serialization.Dump_Input` is private. A dump is built with
  `Make_Dump_Input (Registry, Root_Id, Options)`, where `Options : Dump_Options` groups the settings (`App_Version`,
  `Env_Prefix`, `Default_Occurrences`, `Help_Long_Name`, `Version_Short_Name`, `Info_Docs`, `Epilogue`, `Unknown_Mode`,
  `Collected_Warning`, `Conflict`, `Shortcuts_Enabled`), the captured argument handles and the hooks. The other feed
  entries are added with the `Add_*` builders, and the feed is read through `Arg_Count` and `Excluded_Count`. The
  former `Make_Dump_Input` overloads are removed, and so is the private package `Aclida.CLI.Dump_Feed`. Every owner of the
  `Options` (the captured handles and the hooks) must be `No_Command` or a command of the tree of `Root_Id`: the
  precondition states it, checked with `Is_Dump_Owner (Registry, Root_Id, Id)`, the public owner query of the dump.
- The per-command `Add_Argument`, `Add_Flag` and `Add_Option` require `Command_Id` to be a command of the root
  (`Is_Registered_Command`, added to their existing precondition; the `Assertion_Error` names the command). A
  declaration on an unknown ID was recorded and could never be used; it now violates the precondition.
- `Aclida.CLI.Command.Serialization.Builtin_Role_Entry.Role` is the subtype `Feed_Builtin_Role` (no `No_Role`): a
  built-in command entry in the dump input always carries a role. `Add_Builtin_Command` already skipped `No_Role`.
- `Aclida.Containers.String_Vectors.Empty_Vector` has no default capacity: `Capacity` is required and every call
  states its capacity. The call sites that relied on the former default of 10 now pass `10`; no capacity changed.
- The exit-code state of a `Command` is an opaque store: its declared codes and its installed style (formerly the
  `Exit_Codes` and `Exit_Code_Style_Installed` components) are reachable only through `Add_Exit_Code`,
  `Has_Exit_Code`, `Get_Exit_Code_Count`, `Get_Exit_Code_Entry`, `Set_Exit_Code_Style` and `Get_Exit_Code_Style`.
  Whole-value assignment of a store is still allowed and keeps the state consistent. `Command_Registry` is a private
  type: use `Command_Count`, `Get_Root_Id`, `Has_Root`, `Get_Command`, `Initialize_Root` and `Add_Subcommand`. The entries and the style
  cannot be read or written field-wise (pre-release, no compatibility shim).
- The string tokenization and parse entry points (`Lexer.Tokenize`, `Lexer.Tokenize_Args`,
  `Lexer.Tokenize_Args_With_Options`, `Parser.Parse`, `Parser.Parse_String`) are no longer public API. Production
  parses argv through `Lexer.Tokenize_Args_Leveled` and `Parser.Parse_With_Options`; the test project reaches the five
  through `Aclida.CLI.Parsing.Lexer.Test_Seam` and `Aclida.CLI.Parsing.Parser.Test_Seam`. No behaviour change.
- Delimited option values split in linear time on every back end, not quadratic on `uxstring` (KI-046: 2,000 fields
  61 s before, 0.36 s after, with `alr exec`). Behaviour changes with it, on every back end: invalid UTF-8 in argv and
  environment values becomes U+FFFD (`uxstring` raised `DATA_ERROR`, `standard` kept the raw bytes); surrogates and
  values above `10FFFF` become U+FFFD (`standard` used `?`); a leading U+FEFF is kept (`uxstring`, `wide_string` and
  `wide_wide_string` dropped it); length bounds, the `?` of patterns and the character-set rules count code points
  (`été` has length 3 on `standard`, was 5); a non-ASCII custom delimiter matches by code point on `standard`
  (it matched a byte before; ASCII delimiters are unchanged). The helpers `Delimited_Field_Count`, `Delimited_Field` and
  `Delimited_Field_Span` are removed in favour of `Split_Delimited` and `Field_Count_Up_To` (pre-release, no
  compatibility shim).
- `Create_Registry` is removed. A `Command_Registry` declared without an initial value is the empty registry
  (`Root_Id` defaults to `No_Command`), so no registry is returned by value (ADR-0043 D20a).
- The context's level-aware lookups (`Get_Option`, `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option`,
  `Get_Option_Chain`) see the last occurrence of a `Last_Wins` option: the superseded entries leave the context
  (ADR-0043 D2). Before, they returned the first occurrence.
- `Option_Result` is a private type (ADR-0043 D13). `Found` is removed; `Has_Value` is replaced by
  `On_Command_Line` (the command line supplied the option) and `Has_Bound_Value` (a value is bound), and `State`
  and `Source` are added. `Get_Value` requires `Has_Bound_Value`. The context's `Add_Option` is replaced by
  `Record_Occurrence`, and `Remove_Option_Entries` is added.
- A command-line occurrence, bare included, blocks the environment, configuration-provider and default
  values (ADR-0043 D12).
- `x-aclida-implicit-value` is emitted for every declared implicit value, including `""` (ADR-0043 D16d).
- An absent flag takes the `Default` value source (ADR-0043 D17): every flag carries a declared
  default (`False` unless declared `True`), so an absent flag reports `Default` with no value bound.
  Before, it reported `Unset`. `Is_Set` and `Get_Flag` are unchanged.
- A configuration provider that answers `Found` with no value leaves the source `Unset`, so the
  declared default applies (ADR-0043 D18). Before, the provider stamped its source and the default
  was not applied.
- A failure text is bounded to 65 536 characters (`MAX_FAILURE_TEXT_LENGTH`): a longer text is cut and ends with
  ` [truncated]`, inside the bound, and a long failure text never raises (human decision 2026-11-09, FIXED-9,
  `llr_1_cmd.51`). The dedupe key of the later texts is bounded by `MAX_REPORTED_TEXTS_LENGTH`. The concatenations that
  build the message are proved (the nine audited `String_Type` findings are closed; the anystrings length contracts,
  commit `6e1b617`, are pinned in `tools/ci/siblings.txt`).
- A failure recorded by a middleware before its `Next` now freezes the exit code for the handler and everything after
  it: a handler's `Set_Exit_Code` no longer overwrites the recorded error's exit code (strict first failure wins,
  human decision 2026-11-08; E-pull step 8, `llr_1_cmd.34`). A run that a middleware fails before its `Next` and that
  the handler then sets to exit code 4 now exits with the recorded error's code (1).
- A later failure text is reported once, wherever it stands in the message: after the texts `a`, `b`, `c` and then `b`
  the message is `a; b; c` (it was `a; b; c; b`). Texts are matched whole (human decision 2026-11-08, E-pull step 8,
  `llr_1_cmd.22`).
- `Prerequisites.Predicates.Evaluate_All` is replaced by `Evaluate_Predicate (Command, Context, Index, Evaluation)`,
  which evaluates the prerequisite at `Index` alone. The execution machine asks for the predicates one at a time, in
  declaration order, and stops at the first one that does not hold or raises (E-pull step 6, `llr_1_cmd.30` to
  `llr_1_cmd.32`). No public caller of `Evaluate_All` existed outside the library: the test suites were adapted.
- First failure wins for every failure (ADR-0042, 2026-11-07). A later error, exit code or post-handler hook
  rejection no longer replaces the failure already recorded in a run: the run keeps that failure's status, message
  and exit code, and a rejection's message follows after `"; "`. A raising custom predicate runs the post-handler hooks
  and the finalizers, as a raising middleware does; the handler does not run. Once a failure is recorded, a later
  exit code set by a hook, or by a middleware after its `Next`, no longer changes the run's exit code; later error
  texts are reported after the first. A raise that keeps a non-zero exit code is recorded as an error, so the hooks
  observe it.
- A phase transition no longer erases a recorded failure (ADR-0042, 2026-11-08). A middleware that records an error
  before its `Next` keeps its status, exit code and message when the handler raises after it; the run no longer ends
  as a success with that exit code. The raise is reported in the callback message.
- `Aclida.CLI.Value_Providers.Lookup_Result` and `Aclida.CLI.Shortcuts.Lookup_Result` take a
  default discriminant, `Status => Absent`. An object declared without an initial value is now
  unconstrained and can receive any status through an `out` parameter. Existing code that
  declares these objects with an initial value needs no change (ADR-0042 layer 6).
- An exception raised by a value or shortcut provider while `Run` binds an argument or expands
  the command line no longer propagates out of `Run`. It is caught and reported as the
  `callback-error` internal error with the exception name and message, exit code 3. A run that
  already failed keeps its exit code, and the `On_Finalize` hooks observe the raise
  (`llr_20_shell.54`, `llr_20_shell.55`, `llr_20_shell.56`, `llr_20_shell.57`, ADR-0042 layer 7).
- `Serialize_To_JSON` (both overloads) is a procedure: `Serialize_To_JSON (Input, Document, Outcome)` and
  `Serialize_To_JSON (Registry, Root_Id, Document, Outcome)`. It no longer returns the document as a function
  result. A provider that raises gives `Outcome` `Callback_Raised` with the exception name and message, and an empty
  document (`llr_21_command_ir_json_dump.26`).
- `Bind_Shortcuts` takes an extra `Outcome : out Aclida.CLI.Callback_Outcome.Outcome` parameter (last). A raising provider
  gives `Callback_Raised` and an unexpanded argv (`llr_20_shell.58`).
- `Register_Shortcut_Provider` (both overloads) takes an extra `Outcome : out Aclida.CLI.Callback_Outcome.Outcome`
  parameter (last). A raising provider is refused with a failure `Result` and `Callback_Raised` (`llr_20_shell.59`).
- New package `Aclida.CLI.Callback_Outcome`: `Outcome` (`Status` `Ok` or `Callback_Raised`, `Exception_Name`,
  `Exception_Message`), `Success`, `Is_Ok` and `Raised_Outcome`. Errors are values, not exceptions, in these APIs
  (human decision 2026-11-06).
- `__dump-registry` on a handler-only root reports a raising provider as `callback-error` with exit code 3
  (`llr_20_shell.60`).
- An exception raised by a command handler no longer propagates out of `Run`. It is
  caught and reported as the `callback-error` internal error with the exception name and
  message, exit code 3, as for a hook, a middleware or a custom prerequisite predicate. A
  run that already failed keeps its exit code, the handler's own effects (exit code,
  error state, reported diagnostics) are discarded, and the post-handler hooks and the
  finalizers still run (`llr_1_cmd.24`, `llr_1_cmd.22`, `llr_7_exit_codes.17`, ADR-0042 § 3).
  The handler is stored as an opaque `Aclida.CLI.Handler_Handle.Handle`, and
  `Handler_Procedure` is a subtype of `Aclida.CLI.Handler_Handle.Callbacks.Handler_Callback`;
  `Get_Handler` returns the handle. A handler is still passed as `Foo'Access`
- A raising hook (every kind, including the legacy pre and post hooks) or custom prerequisite predicate is
  recorded in the run's context as the `callback-error` outcome before the later hooks and the finalizers run,
  so they observe the error state, its message and exit code 3; a run that already failed keeps its exit code
  (`llr_3_hooks.18`, `llr_3_hooks.8`, `llr_2_cmd_prerequisites.10`, ADR-0042 layer 5).
- Middleware is carried in opaque handles (`Aclida.CLI.Middleware_Chain.Handle`), and
  the middleware chain position is an explicit `Aclida.CLI.Middleware_Chain.Chain` value
  passed to each middleware, replacing the package variable `Chain_State`. A middleware
  takes `Next : in out Chain` (was `Next : Next_Procedure`) and continues the chain with
  `Proceed (Next, Context)` (was `Next (Context)`); `Next_Procedure` is removed.
- A middleware that raises is reported as the `callback-error` internal error with exit
  code 3, as a predicate and a hook already are. A raise after `Next` keeps the outcome of
  the chain below it, and discards the middleware's own later effects.
- `Execution_Result` carries two more components, `Callback_Raised` and `Callback_Message`
  (default: no raised callback), for a hook or a middleware that raised: a post-handler
  hook after the handler failed, or a middleware before or after the handler. They were
  named `Hook_Raised` and `Hook_Message` before this change. A record aggregate of
  `Execution_Result` ends with `others => <>`. The context metadata key
  `raised-hook-message` is removed
- Named hooks and the legacy pre/post run hooks are carried in the registry as
  opaque handles (`Aclida.CLI.Hook_Handle.Handle`, `Aclida.CLI.Legacy_Pre_Hook_Handle.Handle`,
  `Aclida.CLI.Legacy_Post_Hook_Handle.Handle`), so the registry's equality is
  SPARK-provable (`llr_3_hooks.17`, ADR-0042). The hook result literals moved to
  `Aclida.CLI.Hook_Types`: write `Hooks.Hook_Types.Hook_Continue`, not
  `Hooks.Hook_Continue`. A hook procedure is still passed as `Foo'Access`
- An exception raised by a hook (named, legacy pre or post, `On_Finalize`, error
  hooks) no longer propagates out of `Run`. It is caught and reported as the
  `callback-error` internal error with the exception name and message, exit code 3,
  as for a custom prerequisite predicate. A run that already failed keeps its exit
  code, and the hook failure is still printed (`llr_3_hooks.18`, `llr_3_hooks.8`,
  `llr_7_exit_codes.17`, ADR-0042 § 3)
- Custom prerequisite predicates are carried in an opaque handle
  (`Aclida.CLI.Predicate_Handle.Handle`) that command records store. The
  `Predicate_Function` type moved to `Aclida.CLI.Predicate_Handle.Callbacks`;
  a `null` predicate no longer compiles, and a custom prerequisite built by hand without
  `Require_Predicate` evaluates as not satisfied (`llr_2_cmd_prerequisites.9`,
  ADR-0042, which supersedes ADR-0040)
- `Require_Predicate` and `Evaluate_All` moved from `Aclida.CLI.Prerequisites` to
  the child package `Aclida.CLI.Prerequisites.Predicates`. `Evaluate_All` is now a
  procedure with an `out` result and an effect on `User_Code.World`, because
  evaluating a custom predicate calls user code (ADR-0042). Callers write
  `Prerequisites.Predicates.Require_Predicate (Foo'Access)` and
  `Prerequisites.Predicates.Evaluate_Predicate (Command, Context, Index, Evaluation)` (see the entry below)
- A custom prerequisite predicate that raises an exception is reported as an
  internal error with the exception name and message, diagnostic code
  `callback-error`, exit code 3, and the handler does not run. It is no longer
  folded into a failed prerequisite
  (`llr_2_cmd_prerequisites.10`, ADR-0042)
- Typo suggestions use `Aclida.CLI.Damerau_Levenshtein`, an in-house SPARK
  optimal string alignment distance, in place of the vendored `distance` crate
  (removed from the dependencies). Output is unchanged for inputs up to 256
  code points; a longer name gets no suggestion (`llr_19_config.15`)
- The shell-completion backend and registry are proved free of run-time errors
  (`llr_20_shell.32`, `llr_20_shell.51`, `llr_20_shell.52`). Observable changes:
  - A shell backend's name, aliases and display name are at most
    `Max_Name_Length` (256) characters, and its usage example and the
    application name at most `Max_Text_Length` (4096).
  - A registry holds at most `Max_Registered_Backends` (64) backends; a
    registration past that limit fails with `shell backend registry is full`.
  - `Matches_Name`, `Is_Version_Supported` and `Generate_Install_Instructions`
    on a backend, and `Registry.Find`, are procedures that return their result
    through a final output parameter.
  - `Name`, `Display_Name`, `Usage_Example` and the four detection-variable
    functions of a backend are no longer abstract: each has an empty default
    that a backend overrides.
  - `Shell_Backend_Registry` is an untagged private type, and its operations
    require `Is_Valid`.
- A crate created with `alr init` builds against `aclida_cli` without adding
  `-gnat2022`: the library exports it through its Alire environment (W5-Q5)
- The mutual-exclusion diagnostic uses `cannot be used together`, matching the
  diagnostic style guide
- Environment-variable type markers in help use the placeholder roles
- `docs/contributing/diagnostic-messages.md` is a contributor rule set

- A value that fails conversion is reported as a result, never as an exception,
  whatever its source (command line, environment variable, configuration
  provider, default): every constrained family, the boolean variables and the
  shell selector return the failure with its diagnostic (`llr_9_val.32`). An
  exception that escapes a user validator is a defect and propagates
  (`llr_9_val.33`). Enumeration values written as Ada literals and the
  completion word index are read without an exception; accepted and rejected
  texts are unchanged. A prerequisite on a path ignores only file-system
  refusals; any other exception is no longer hidden. A defect raised during
  TAB completion is reported as `internal-error` (exit 3) instead of being
  swallowed.

- Every string conversion (integers, modular, floats, fixed-point) reads its
  numeral through `Radix_Literals.Parse_Exact` and rounds or range-checks the
  exact value, and no conversion raises on caller data (`llr_9_val.28`,
  `llr_9_val.29`). Observable changes:
  - A value beyond the float range is `Value out of Float range` (or `Value out
    of range or not an integer` for integers), where a huge exponent was
    `Invalid number format` (the old 1,900-digit budget). `1e5000` and
    `16#1#E6432` are out of range. The numeral reader still bounds its input:
    a significand beyond 10**1900 or an exponent written with more than 1,900
    digits is `Invalid number format`, whatever the value.
  - A literal below half the smallest subnormal converts to a zero, whatever its
    exponent up to that digit limit: `1e-2000` is `0.0`, where it failed with the
    budget error; `1e-99999999999999999999` is `0.0` too.
  - A decimal significand of up to 1,900 digits converts with any exponent that
    keeps the value in range, `1` repeated 1,900 times with `e-1901` included
    (about 0.0111): the denominator is kept as `5**K`, with the `2**K` in the
    binary exponent, so it stays below the 6,400-bit working budget. A fixed-point
    type converts through the same bounded arithmetic. What is left over is
    reported as `Value too precise to convert exactly` (`llr_9_val.31`), never as
    an invalid format: only a `Small` whose numerator or denominator has more
    than 512 bits, or an operand beyond 6,400 bits, reaches it.
  - Fixed-point conversion rounds to the nearest multiple of `Small`, ties away
    from zero, after checking the exact value against `First .. Last`
    (`llr_9_val.30`); `llr_9_val.29` (ties to even) now covers `Float` and
    `Long_Float` only.
  - `-0` converts to a negative zero for Float and Long_Float, as `-0.0` already
    did.
  - Long_Float results of decimals with an exponent are the correctly rounded
    value of the numeral: `-2.25e10` was `-2.24999997440000E+10` (computed through
    a single-precision intermediate) and is now `-2.25e10`.
  - Based real literals (`16#F.8#E1`) stay rejected, and the integer rule is
    unchanged: `1e3`, `1.0` and `7e0` are not integer literals.
  - This needs radix_literals 0.1.1 (tag v0.1.1, 7fcdeb1), the first release with
    `Parse_Exact`.
- The parse tree, the value providers, the shell backend registry and
  `Aclida.Results` are proved free of the T3-1 packet D run-time and
  equality-contract checks (34 baseline findings). Observable changes:
  - `Value_Providers.Append` and `Append_Segment` require a vector that is not
    full (`Length < Natural'Last`).
  - `Aclida.Results` constructors and predicates (`Success`, `Failure`, `Ok`,
    `Err`, `Is_Success`, `Is_Failure`, `Is_Ok`, `Is_Err`) are expression
    functions over the discriminant of `Functional.Result`, no longer renamings.
  - The registry handle carries its registration slot, which is what its
    equality compares.
- A `Run` invoked while another `Run` is in progress is rejected: it returns
  `Exit_Internal` and writes a fixed error line, without touching the outer run's
  state. The rejection is a permanent contract (ADR-0013).
- A raising validator, translator or predicate is reported as a numbered
  `callback-error` (exit code 3). A validator's failure text is redacted when it
  holds a sensitive value, and the failures of a run are numbered before their text
  is built (T3-6c and T3-11, 2026-11-13 and 2026-11-20).
- Help and version output lists the failures of a run in recording order, not in
  list position (2026-11-14).
- A sensitive value is masked when a parameter equals it or holds it as a whole
  delimited occurrence, ignoring case. A parameter that holds the value only inside
  a longer word is passed unchanged. The failure report is redacted before it is
  bounded (2026-11-20).
- Internal (Track 3 S2, 2026-11-07 to 2026-11-17): the failure-text accessors are
  in SPARK with their length obligations audited (T3-8); `Root_Command.Internal`
  stays the private copy-out seam of the help builder (T3-10, decision only).

- Metadata vector equality compares the key and the value (it compared the key only).
- Redaction of sensitive values matches the lower-cased text and values with `Simple_To_Lower`, which keeps the
  length of the text: a value is found at its own positions, and a text whose lower case had another length is no
  longer masked wholesale. On the `standard` back end the 25 code points whose simple lower-case form has another
  UTF-8 length (for example U+0130) are compared as they are; the other back ends fold them.
- Case-insensitive comparisons of names, values, aliases and shell names (command and option names, enumeration
  values and aliases, boolean values, completion shells, locale tags, suggestion distance) use `Simple_To_Lower`
  (simple case folding, one code point to one) instead of the full `To_Lower`. ASCII behaviour is unchanged.

- `Aclida.CLI.Arguments.Type_Info.Float_Digits` is a `Positive` (the digits of a float type are at least 1). The dump of
  an enumeration `x-aclida-type` always carries its `values` array (`[]` when no value is declared) and each value's
  `image` (`""` when the value has no Ada image); a float `x-aclida-type` always carries `digits`. The forms are
  stated in `llr_21_command_ir_json_dump.22`. Pre-release, no compatibility shim.
- New public `Aclida.CLI.Arguments.Get_Flag_Default (Argument_Instance : Argument_Access) return Boolean`, the boolean
  default of a flag read from the flag itself (requires a flag: `Is_Flag` is its precondition).
- `Aclida.CLI.Validation.Condition_Interface.Handle_Vectors` holds non-null `Argument_Access` handles, and the
  value-provider and shortcut feeds of `Aclida.CLI.Command.Serialization` hold non-null provider handles in
  indefinite vectors. A null entry is no longer representable, so the emitter's null guards on these entries are
  removed (KI-048 P7e-1). Pre-release, no compatibility shim.
- `Set_Mode` is a function returning `Aclida.CLI.Types.Validation_Result`. It refuses `Mode_Topic` for the root command:
  the result is an error and the mode is unchanged (KI-048 P7e-8). `Set_Direct_Mode` and `Set_Hybrid_Mode` are unchanged.
- `Set_Options_Format_Config` is a function returning `Aclida.CLI.Types.Validation_Result`. An invalid configuration is
  refused with an error and the previous configuration is kept. Its precondition and the explicit `Assertion_Error` are
  removed (KI-048 P7e-8). `Is_Valid_Options_Format_Config` stays public.
- Lot 1b (D-i, D-m): `Condition_Interface.Explain` is added: one evaluation gives the outcome and the witnesses of that
  outcome (`llr_9_val.37`). `Role_Absent` is added to `Involvement_Role`. `Involvement_List` is now a private type read
  through the new `Length` and `Element`; `Add` is unchanged. `Items`, `Count`, `MAX_INVOLVED` and `Involvement_Array` are
  removed, and a failed rule no longer drops its involved arguments above a fixed capacity (`llr_15_diagnostics.18`).
- `Command_Registry` (KI-051, K1a): the commands are stored in an unbounded vector that grows on demand, instead of a
  vector preallocated to `Max_Commands` (256) entries. The public API is unchanged, and `Max_Commands` still bounds the
  registry.
- `Command` (KI-051, K1b): the aliases, subcommands, exit codes, option definitions and prerequisites are stored in
  unbounded vectors that grow on demand, instead of vectors preallocated to their maxima in every command record. The
  public API is unchanged; each bound stays a precondition of its `Add_*` operation.

### Fixed
- A shortcut no longer shadows a real sub-command (KI-049): when the first argument is the name or an alias of a
  sub-command, the real command runs and no shortcut is expanded for it. The built-in `shortcut add` refuses such a
  token with the section 8.3 message.
- Typed string values read from an environment variable: `Strings.Has_Typed_Value` and `Get_Typed_Value` now see the
  environment value and the declared default, as the other typed families do. The constraints of the type (range,
  lengths, character sets, validators) apply to them (ADR-0043 D16h, `llr_17_env.26`).
- `Aclida.Reflow` no longer converts text to Latin-1 before it wraps, fills, indents or truncates it: non-Latin-1
  code points keep their UTF-8 octets, and their width is measured on the UTF-8 text.
- Flag given as `--no-x` (a defect already on `main`, 4f6f6f2c): `Context.Get_Local_Option` read `true`, as text and as raw
  octets, while `Args.Get_Flag` gave `False`. The context entry now keeps the polarity of the occurrence and reads
  `false`. `Context.Record_Occurrence` and `Command.Options.Make_Occurrence` take the new parameter `Is_Negated`.
- Typed values of `Fixed_Point` and `Modular` types (a defect already on `main`): a value supplied only by an
  environment variable had `Value_Count = 0`, so `Get_Value` raised `Constraint_Error` while `Has_Value` was true. The
  environment value is now stored and read like the other typed families.
- README Quick Start (`README.md`): the block did not compile. It was a fragment (a `...` line, no `with` clauses, and
  `Strings` used without its instantiation). It is now the complete program of the new `readme_quickstart` example, and
  `tools/check_readme_example.sh` plus an e2e scenario keep it compiling and printing what the README shows.
- Test suite on the `vss` back end (KI-051): the test suite no longer exhausts the heap under a 6 GiB limit
  (maximum resident set 747 MiB after K1a; `VmHWM` 604 324 kB on `vss` and 278 252 kB on `standard` after K1b).
  Registries and command records reserve their entries on demand.
- Lot 1b (D-i): a rule whose condition is false because an option is absent names that absence, in place of the
  unnamed forbidden or required option: `when '--age' is absent, '--nightclub' cannot be used`. The absence has no span.
  With a `With_Message` text that does not name it, the absence is given in a `note:` (`llr_15_diagnostics.7`).
- Lot 1b (D-i): `Rule_Text` no longer omits the presence of an option in front of a negated value test
  (`when not ('--age' < '18')`, not `'--age' < '18'`).
- Lot 1b (D-i): in a failed rule, each operand of `Or` is evaluated once, and an operand that short-circuits names nothing.
- Lot 1b (D-i): the arguments of a condition are no longer mixed with the arguments of an exclusion: `options '--a', '--b'
  cannot be used together` lists the present options only.
- Internal error (D-n): an exception message that is not valid UTF-8 is rendered with one U+FFFD per ill-formed
  sequence (`EF BF BD`), on every back end. The wide back ends no longer double-encode the raw bytes.
- Completion: the Zsh, Fish and PowerShell backends write the directive line without the leading space of
  `Natural'Image`, as the Bash backend already does (`0`, `16`, not ` 0`, ` 16`).

### Deprecated
- Nothing yet

### Removed
- `Aclida.CLI.Hooks.Hooks_Equal`, the public `Hook_Entry` record and the public `Hook_Vectors` instance are removed
  (KI-048 P7e-4a). `Hook_Vector` is a private type: the registry is read through `Empty_Hook_Vector`,
  `Hook_Total_Count` and `Hook_Summary_At`, so `Contains`, `Find` and vector equality on a hook registry no longer exist.
- `Aclida.CLI.Commands.Root_Command.Get_Engine` is removed (KI-048 P7e-8). It returned the execution engine by value, so a
  handler attached to the returned copy never reached the root. No replacement: hooks are registered through the root's
  registration procedures.
  The `Hook_Vector (Max_Total_Hooks)` subtype is replaced by `Hook_Vector`.
- The framework no longer advertises `help` and `version` sub-commands on a
  leafless root, nor copies the whole command registry in the help path
- `Root_Command.Get_Registry` is removed. Use `Has_Root`, `Command_Count` and
  `Get_Command (Root, Id)`, which read the registry in place (ADR-0043 D4, D5)
- `Aclida.Conversion` no longer exposes the
  `Long_Long_Float` conversion API: `To_Long_Long_Float` (from a `String_Type`
  and from a `Valid_Big_Real`) and `Long_Long_Float_Results`. Use `To_Float` or
  `To_Long_Float`. The 80-bit `Long_Long_Float` of x86_64 is outside GNATprove's
  float model (KI-044), so the public float surface is `Float` and `Long_Float`
  only (`llr_9_val.27`).
- `Aclida.CLI.Parsing.AST.Get_Option_Value` is removed. It returned the first
  occurrence's value and could not tell an absent option from an empty or bare
  one; read the parse tree's option nodes (`Has_Value`) instead.
- `Aclida.Containers.Integer_Vectors` is removed. It had no user in the repository.
- `Aclida.Containers.String_Vectors.Create` is removed. `Empty_Vector (Capacity)` is the single constructor.
- `Aclida.CLI.Context.Metadata_Equal` is removed: the metadata vector uses the predefined equality (see Changed).
- `Aclida.CLI.Middleware_Chain.Count_Of` is removed. It had no caller.


### Fixed
- A defect that leaves a run no longer loses its own exception when the internal-error diagnostic cannot be written: the
  original occurrence is saved before the diagnostic and re-raised, so the caller gets its name and message (KI-048
  P7e-15b, `llr_7_exit_codes.17`).
- A second `Register_Builtin_Shortcut_Command` call on the same root no longer duplicates the `shortcut` subcommand tree
  (duplicate help, completion and dump entries, two more argument slots): the tree is installed once per root, and the
  call replaces only the provider that `shortcut add` and `shortcut remove` target (KI-048 P7e-15a, `llr_20_shell.22`).
- An empty first word after a command with sub-commands is an unknown command: `error: unknown command ''` with the usage
  exit code, instead of running the command with the empty word (KI-048 P7e-13, `llr_8_parse.56`). A word that begins with
  a dash is still an option.
- A deprecated positional is named as an argument: `warning: argument 'file' is deprecated` (it read
  `option 'data.txt' is deprecated`, with the typed value as its name). Options and flags keep their text (KI-048 P7e-12,
  `llr_15_diagnostics.12`).
- With several forbidden arguments, or several arguments that require one, the primary span is on the first one in
  command-line order, not in rule order; the others carry secondary spans (KI-048 P7e-11, `llr_15_diagnostics.7`).
- A condition on a value with a `With_Message` text and a missing argument puts the primary span on the insertion point,
  the value carries a secondary span (KI-048 P7e-11, `llr_15_diagnostics.7`).
- An error reported by an `On_Finalize` hook after a handler chose exit code 4 no longer changes the code: the run keeps 4,
  the first failure decides (`llr_7_exit_codes.20`).
- A recorded binding error is no longer lost when an `On_Post_Parse` hook raises or rejects after it: its text is written
  joined with the raise or the rejection (`recorded text; rejection`). The reported diagnostics are written in the order
  they were recorded: those recorded before the binding error first, the joined line, then those recorded after it. The
  first failure in that order decides the exit code (`llr_7_exit_codes.19`, `llr_3_hooks.14`). When several values are
  invalid, only the first binding error carries the join; the other binding errors are written after it unchanged, in the
  order of a run without a hook, and none is lost.
- `help <unknown>` after a hook warning writes the warning first: the diagnostics of the help request are written in the
  order they were recorded, not sorted by position (`llr_7_exit_codes.19`).
- A flag's `x-aclida-default` in the command IR dump is `"true"` or `"false"` from the flag's Boolean default. It was
  omitted when an application flag type returned an empty `Get_Default_Value_As_String`.
- The command paths of the command IR dump (a reference's `command`, a hook's `command`) are complete at any depth: they
  were truncated beyond 16 levels. `Has_Circular_Dependency` no longer misses an ancestor more than 16 levels up.

- Internal: the help group sort no longer uses a 1.9 MB stack temporary (KI-037); group order is unchanged.
- The environment source is stamped as soon as one field of a delimiter-split value is stored, even when a later field fails; the lower sources then do not apply (ADR-0043 D19).
- The value source of a captured handle is stamped once per counted command-line
  occurrence and only when a value is stored: a failing environment or provider
  conversion no longer leaves a stale `Environment` or `Configuration_Provider`
  source, and a `Last_Wins` reset clears the source with the value (ADR-0043).
- A command line that holds more option, flag and value occurrences than the
  execution context mirrors (`Max_Extended_Options`, 64 by default) ends the run
  with a usage error naming the occurrence and the limit instead of failing a
  precondition (`llr_8_parse.53`, KI-045). The `Max_Options_Context` crate
  configuration key is gone: the context capacity is `Max_Extended_Options`.
- `Arity.Split_By_Delimiter` reports a value with more than `Max_Values` fields
  through `Value_List.Truncated` instead of failing a precondition
  (`llr_8_parse.54`).
- Fixed-point conversion no longer exhausts the `Big_Integer` capacity
  (`STORAGE_ERROR`) on a 1,900-digit input: the range test and the rounding no
  longer go through `Big_Reals` or GNAT's `Fixed_Conversions`, whose ordering and
  `From_Big_Real` cross-multiply their operands, and a `Small` beyond 128 bits no
  longer needs GNAT's `Long_Float` fallback.
- `To_Float` and `To_Long_Float` of a 1,900-digit significand with an exponent
  of `e-1901` and below convert (they were `Invalid number format`).
- A string conversion no longer raises `CONSTRAINT_ERROR` from the Vaton
  float conversion: `showcase_app tag svc-x --ratio 8e39` now prints
  `error: value '8e39' is not a number in the range 0 .. 1` and exits 2.
- `To_Long_Float` of a decimal with an exponent no longer loses precision in a
  single-precision intermediate (see *Changed*).
- A reader that closes the output pipe (`prog | head -1`) is a lost reader,
  not an error: the sink stops writing, prints no diagnostic, and the run
  exits 141 (128 + SIGPIPE) (llr_39_nfr.8, first GitHub CI run)
- Any other stdout/stderr write failure (a full disk on `app > out.json`, an
  I/O error, an EBADF) is reported instead of being mistaken for a lost
  reader: a diagnostic names the stream and the OS error, and the run fails
  (llr_39_nfr.9). The standard streams are now written by one C call that
  also captures the errno of a failure, compiled with `aclida_terminal`
  (llr_39_nfr.10), so a stale errno can never silence a real error. Before
  every framework write the application's `Ada.Text_IO` buffers (all three
  flavours, both streams) are flushed, so a handler's buffered line cannot
  appear after a framework diagnostic. A flush that loses the application's
  buffered bytes on a live stream is reported rather than silent
- KI-037: the help path no longer builds a ~9 MB registry copy in its frame;
  the internal `Copy_Registry` seam fills the heap record in place
- FG-9: `checkout-siblings.sh` links next to the requested worktree
- FG-5/FG-6/FG-7: requirement gaps and the W-RS3 warning on `llr_1_cmd.17`
- Follow-up B: stale `showcase_app`/`doc_producer_demo` docgen fixtures
- Follow-up C: the mutual-exclusion msgid no longer uses the modal "may"

- The exit code of a run is decided only by a failure that ended it (T3-11, 2026-11-20).
- A callback error recorded before a help or version request exits 3 with that output
  (T3-6c, 2026-11-13).
- A bare group keeps its success when its handler number is reserved (2026-11-20).
- The failure report of a consultation is masked when it holds a redacted value
  (2026-11-20).

### Security
- Nothing yet
