# W3-RE report — T3-C5 (`llr_19_config.3/.5/.6/.7/.8/.9/.11`)

Batch W3-RE, branch `track2/w3-re`, worktree
`/Users/heziode/.paseo/worktrees/17iq30tk/track2-w3-re`.

Scope: `libs/cli/tests/src/aclida_unified_defaults_tests.adb` (tests only).

Outcome: the strengthened suite is green; **seven consumer probes FAILED against
the current library and were therefore left out of the commit (rule 2)**. They
are reproduced verbatim in the `CODE DEFECT` section: the help, error,
suggestion and completion consumers do **not** read the `Config` fields that
`llr_19_config.3/.5/.6/.7/.8/.9/.11` require them to read. The committed tests
therefore prove only the first half of each requirement (the `Config` fields are
initialised to their defaults) plus the consumers that *do* go through `Config`
(terminal width, section titles, deprecated label, built-in descriptions).

## Per-item summary

All `--@covers` tags are routine-level.

### llr_19_config.3 — help-layout constants and `Config` fields

- **Rewritten** `Test_Help_Layout_Constants` (`--@covers llr_19_config.3`):
  keeps the five constant checks and adds the matching `Config` assertions
  (`Config.Terminal_Width.Mode/Fallback`, `Config.Indent`,
  `Config.Option_Width`, `Config.Definition_List_Gap`,
  `Config.Width_Cap_Percent`). Fails if `Aclida.Defaults`' elaboration stops
  initialising any field from its constant (defect: removed initialiser in
  `aclida-defaults.adb`'s `Config := (...)` aggregate).
- **Added** `Test_Config_Terminal_Width_Reaches_Help`
  (`--@covers llr_19_config.3`): sets `Config.Terminal_Width := (Forced, 45)`,
  renders `Root.Generate_Help (App)` with the default width and compares it with
  `Root.Generate_Help (App, Width => 45)`. Fails if the default expression of
  `Generate_Help`/`Build_Help_Document` stops coming from
  `Resolved_Terminal_Width` (i.e. `Config.Terminal_Width` is bypassed).
- **Defect (not committed)** `Test_Config_Indent_Reaches_Help`: proves the
  help-rendering reference uses `Config.Indent`. Fails today.

### llr_19_config.5 — section titles / usage tags / usage prefix

- **Rewritten** `Test_Help_String_Defaults` (`--@covers llr_19_config.5`, was
  `llr_19_config.5 llr_19_config.6`): keeps the six non-empty default checks and
  adds the matching `Config` assertions for every title
  (`Title_Options/Arguments/Commands/Topics/Environment/Exit_Status/Examples/
  See_Also/Inherited_Options`), `Tag_Options`, `Tag_Command`, `Prefix_Usage`.
  Fails if any `String_Default_Func` field is not initialised to its expression
  function.
- **Added** `Test_Config_Title_Reaches_Help` (`--@covers llr_19_config.5`):
  overrides `Config.Title_Options` and asserts the custom title appears in the
  rendered help. Fails if help building stops reading
  `Config.Title_Options.all` (help-builder.adb:697).
- **Defect (not committed)** `Test_Config_Usage_Prefix_Reaches_Help`: proves
  `Config.Prefix_Usage` reaches the rendered usage line. Fails today.

### llr_19_config.6 — annotation templates and `Config` fields

- **Added** `Test_Annotation_Template_Defaults` (`--@covers llr_19_config.6`):
  asserts every annotation `Config` field equals its default
  (`Annotation_Default_Prefix/Suffix`, `Annotation_Allowed_Prefix`,
  `Annotation_Env_Prefix/Suffix`, `Annotation_Env_Sensitive`,
  `Annotation_Env_Allow_Empty`, `Deprecated_Label`). Fails if any initialiser is
  dropped or mismapped.
- **Added** `Test_Config_Deprecated_Label_Reaches_Help`
  (`--@covers llr_19_config.6`): overrides `Config.Deprecated_Label` on a
  deprecated option and asserts the custom label appears. Fails if the
  renderer/list-layout/help-builder stop reading the field.
- **Defect (not committed)** `Test_Config_Annotation_Prefix_Reaches_Help`:
  proves the `[default: …]` envelope comes from
  `Config.Annotation_Default_Prefix`. Fails today.

### llr_19_config.7 — error-message templates

- **Rewritten** `Test_Error_String_Defaults` (`--@covers llr_19_config.7`): adds
  the matching `Config.Msg_*.all` assertions to the five non-empty checks. Fails
  if a message field is not initialised.
- **Defect (not committed)** `Test_Config_Error_Message_Reaches_Report`: proves
  `Config.Msg_Unknown_Command` is obtained by error reporting. Fails today.

### llr_19_config.8 — numeric suggestion / error thresholds

- **Rewritten** `Test_Error_Threshold_Constants` (`--@covers llr_19_config.8`):
  adds the matching `Config.Max_*` assertions. Fails if a threshold field is not
  initialised from its constant.
- **Defect (not committed)** `Test_Config_Suggestion_Threshold_Reaches_Report`:
  proves the report path reads `Config.Max_Levenshtein_Distance` at report time.
  Fails today (package constants frozen at elaboration).

### llr_19_config.9 — completion upper bound

- **Rewritten** `Test_Completion_Defaults` (`--@covers llr_19_config.9`): adds
  the `Config.Max_Completion_Items` assertion. Fails if the field is not
  initialised.
- **Defect (not committed)** `Test_Config_Completion_Cap_Reaches_Completion`:
  proves the completion subsystem's bound reflects the runtime-tunable
  `Config.Max_Completion_Items`. Fails today.

### llr_19_config.11 — built-in `--help` / `--version` names and descriptions

- **Rewritten** `Test_Builtin_Command_Defaults` (`--@covers llr_19_config.11`):
  adds the four matching `Config.Builtin_*.all` assertions. Fails if a built-in
  string field is not initialised.
- **Added** `Test_Config_Builtin_Description_Reaches_Help`
  (`--@covers llr_19_config.11`): overrides `Config.Builtin_Help_Description`
  and asserts the rendered help carries it. Fails if help-builder.adb:617 stops
  reading the field.
- **Defect (not committed)** `Test_Config_Builtin_Long_Name_Reaches_Help`:
  proves the built-in long name comes from `Config.Builtin_Help_Long`. Fails
  today.

### Unchanged

- `Test_Config_Default_Initialization`, `Test_Config_Function_Pointer_Override`
  (`--@covers llr_19_config.2`), `Test_Exit_Codes` (`--@covers
  llr_19_config.12`).

## CODE DEFECT

Every probe below was added, built and run, and **FAILED against the current
library** (2067 tests run, 7 failed assertions, 0 unexpected errors). Per rule 2
the failing routines were removed from the commit and are reproduced here
verbatim; the failing assertions are the `Assert` in each routine. Library code
was not touched and no test was weakened.

Evidence, per requirement:

- **.3** — `Aclida.Defaults.Config.Indent`, `.Option_Width`,
  `.Definition_List_Gap`, `.Width_Cap_Percent` have **zero references** in
  `libs/cli/src`; the constants `Default_Indent`, `Default_Option_Width`,
  `Default_Definition_List_Gap`, `Default_Width_Cap_Percent` are equally
  unreferenced. The help layout hard-codes the indent/gap default in its
  parameter defaults (`aclida-cli-help-list_layout.adb:408`,
  `aclida-cli-help-renderer.adb:782,905,949,1035,1081`).
- **.5** — `Config.Prefix_Usage`, `Config.Tag_Options`, `Config.Tag_Command`
  have **zero references**; `aclida-cli-help-builder.adb:962` hard-codes
  `"Usage:"` and lines 975/986 hard-code `"[OPTIONS]"`/`"[COMMAND]"`.
- **.6** — the `Config.Annotation_*` fragments are read **only** on the
  `I18n.Active_Translation_Installed` branch
  (`aclida-cli-help-renderer.adb:262-263,291,344-345`); the default (no
  translator) path uses inline literals `"[default: "`, `"Allowed: "`,
  `"[env: "`, `", sensitive"`, `", empty value accepted"`
  (`aclida-cli-help-renderer.adb:277,299,353,357-366`,
  `aclida-cli-help-list_layout.adb:323-327,366`).
  `Config.Annotation_Env_Sensitive` and `Config.Annotation_Env_Allow_Empty` are
  never referenced anywhere.
- **.7** — `Config.Msg_Unknown_Command/_Unknown_Option/_Missing_Required/
  _Invalid_Value/_Relationship_Violation` have **zero references**; the error
  factories use literal msgids (`aclida-cli-errors.adb:309,331`,
  `aclida-cli-commands-root_command.adb:2181,5367`).
- **.8** — `aclida-cli-suggestions.ads:34,40` and
  `aclida-cli-errors.ads:54,57,60` capture `Config.Max_*` into package-level
  `constant`s at elaboration, so a runtime `Config` assignment cannot change
  them; `Max_Suggestions` even ignores `Config` and reads
  `Default_Max_Suggestions`.
- **.9** — `aclida-cli-completion.ads:117` declares
  `Max_Completion_Items : constant Natural := Aclida.Defaults.Config.Max_Completion_Items;`
  and that symbol is **never used** by the completion subsystem.
- **.11** — `Config.Builtin_Help_Long` and `Config.Builtin_Version_Long` have
  **zero references**; `aclida-cli-help-builder.adb:615,618` hard-code
  `"help"`/`"version"`.

### Verbatim failing routines

```ada
   --  Consumer probe (reported, not weakened): help indentation via Config.
   --  @relation(FUNC-CONF-010)
   procedure Test_Config_Indent_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
      App  : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Indent"));
      Opt  : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("alpha"), Description => To_String_Type ("Alpha option"));
      Saved : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Wide_Help  : String_Type;
      Narrow_Help : String_Type;
   begin
      Root.Add_Option (App, Opt);
      Aclida.Defaults.Config.Indent := 7;
      Wide_Help := Root.Generate_Help (App);
      Aclida.Defaults.Config.Indent := 2;
      Narrow_Help := Root.Generate_Help (App);
      Aclida.Defaults.Config := Saved;
      Assert
        (Wide_Help /= Narrow_Help,
         "Config.Indent must drive help indentation (help rendering ignores it today)");
   end Test_Config_Indent_Reaches_Help;

   --  Consumer probe (reported, not weakened): usage prefix via Config.
   --  @relation(FUNC-CONF-011)
   procedure Test_Config_Usage_Prefix_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.5
      pragma Unreferenced (T);

      function Custom_Prefix return String_Type is
      begin
         return To_String_Type ("CUSTOM_USAGE_PREFIX: ");
      end Custom_Prefix;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Usage"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      Aclida.Defaults.Config.Prefix_Usage := Custom_Prefix'Unrestricted_Access;
      Help_Text := Root.Generate_Help (App);
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("CUSTOM_USAGE_PREFIX")),
         "The usage prefix must come from Config.Prefix_Usage (help builder hard-codes 'Usage:' today)");
   end Test_Config_Usage_Prefix_Reaches_Help;

   --  Consumer probe (reported, not weakened): default annotation via Config.
   --  @relation(FUNC-CONF-012)
   procedure Test_Config_Annotation_Prefix_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.6
      pragma Unreferenced (T);

      function Custom_Prefix return String_Type is
      begin
         return To_String_Type ("CUSTOM_DEFAULT_PREFIX");
      end Custom_Prefix;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Annotation"));
      Opt       : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => To_String_Type ("alpha"),
           Description => To_String_Type ("Alpha option"),
           Default     => To_String_Type ("value"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      Root.Add_Option (App, Opt);
      Aclida.Defaults.Config.Annotation_Default_Prefix := Custom_Prefix'Unrestricted_Access;
      Help_Text := Root.Generate_Help (App);
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("CUSTOM_DEFAULT_PREFIX")),
         "The [default:] annotation must come from Config.Annotation_Default_Prefix"
         & " (the non-i18n renderer hard-codes it today)");
   end Test_Config_Annotation_Prefix_Reaches_Help;

   --  Consumer probe (reported, not weakened): error template via Config.
   --  @relation(FUNC-CONF-020)
   procedure Test_Config_Error_Message_Reaches_Report (T : in out Defaults_Test) is
      --@covers llr_19_config.7
      pragma Unreferenced (T);

      function Custom_Message return String_Type is
      begin
         return To_String_Type ("CUSTOM_UNKNOWN_COMMAND_MESSAGE");
      end Custom_Message;

      Saved : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Text  : String_Type;
   begin
      Aclida.Defaults.Config.Msg_Unknown_Command := Custom_Message'Unrestricted_Access;
      Text :=
        Err.Format_Error
          (Err.Unknown_Command_Error
             (To_String_Type ("zzzzz"), Sug.String_Array'(1 => To_String_Type ("status"))));
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Text, To_String_Type ("CUSTOM_UNKNOWN_COMMAND_MESSAGE")),
         "Error reporting must obtain its message text from Config.Msg_Unknown_Command");
   end Test_Config_Error_Message_Reaches_Report;

   --  Consumer probe (reported, not weakened): suggestion threshold via Config.
   --  @relation(FUNC-CONF-021)
   procedure Test_Config_Suggestion_Threshold_Reaches_Report (T : in out Defaults_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
      Saved : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Count : Natural;
   begin
      Aclida.Defaults.Config.Max_Levenshtein_Distance := 0;
      Count :=
        Err.Get_Suggestion_Count
          (Err.Unknown_Command_Error
             (To_String_Type ("statuz"), Sug.String_Array'(1 => To_String_Type ("status"))));
      Aclida.Defaults.Config := Saved;
      Assert
        (Count = 0,
         "The error path must read Config.Max_Levenshtein_Distance at report time"
         & " (errors/suggestions package constants are frozen at elaboration today)");
   end Test_Config_Suggestion_Threshold_Reaches_Report;

   --  Consumer probe (reported, not weakened): completion cap via Config.
   --  @relation(FUNC-CONF-030)
   procedure Test_Config_Completion_Cap_Reaches_Completion (T : in out Defaults_Test) is
      --@covers llr_19_config.9
      pragma Unreferenced (T);
      Saved : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Cap   : Natural;
   begin
      Aclida.Defaults.Config.Max_Completion_Items := 1;
      Cap := Aclida.CLI.Completion.Max_Completion_Items;
      Aclida.Defaults.Config := Saved;
      Assert
        (Cap = 1,
         "The completion subsystem's upper bound must reflect the runtime-tunable"
         & " Config.Max_Completion_Items");
   end Test_Config_Completion_Cap_Reaches_Completion;

   --  Consumer probe (reported, not weakened): built-in long name via Config.
   --  @relation(FUNC-CONF-051)
   procedure Test_Config_Builtin_Long_Name_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.11
      pragma Unreferenced (T);

      function Custom_Long return String_Type is
      begin
         return To_String_Type ("aide");
      end Custom_Long;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Builtin"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      Aclida.Defaults.Config.Builtin_Help_Long := Custom_Long'Unrestricted_Access;
      Help_Text := Root.Generate_Help (App);
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("--aide")),
         "The built-in --help long name must come from Config.Builtin_Help_Long"
         & " (help builder hard-codes 'help' today)");
   end Test_Config_Builtin_Long_Name_Reaches_Help;
```

These routines need the additional context clauses
`with Aclida.CLI.Completion;`, `with Aclida.CLI.Errors;`,
`with Aclida.CLI.Suggestions;` and the renames
`package Err renames Aclida.CLI.Errors;`,
`package Sug renames Aclida.CLI.Suggestions;` (removed from the committed file
with the probes).

## GATE (raw)

1. `cd libs/cli/tests && alr build` — **Success**; the only warnings emitted for
   the touched file are the pre-existing `--@covers` style line and the
   pre-existing `condition is always True` folds on the constant checks
   (baseline 12 `always_true` + 2 `can_only_be_false`, unchanged); no new
   warning.
2. `gmake test` — exit 0, all crates green:
   - libs/cli 2060/2060, 0 failed assertions, 0 unexpected errors
   - libs/docgen 311/311, 0/0
   - libs/style 182/182, 0/0
   - libs/reflow 87/87, 0/0
   - libs/common 90/90, 0/0
   - libs/aclida_terminal 28/28, 0/0
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` —
   `ok uxstring` (2060 passed), `ok wide_wide_string` (2060 passed).
4. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

Note (environment only, no tracked file changed): the fresh worktree had
incomplete Alire solutions (`fulfilment = "missed"`) in
`libs/{docgen,style,reflow}/tests`, which made the tracer unable to resolve the
sibling path dependencies. Running `alr update` in those three test crates
restored a linked solution and `gmake trace-check` then passed.

## W3-RE2

Follow-up on top of `5e629f4`, per human decisions A29 + A31. Tests only;
`libs/cli/tests/src/aclida_unified_defaults_tests.adb` and this report.

- **A29** — the 28 unconsumed `Config` fields (the seven failing consumer probes
  of W3-RE) go to a separate DESIGN episode (wire vs remove per field). The
  probes were **not** re-added.
- **W3RE-R1 (P1)** — the four tests that mutate the package-global
  `Aclida.Defaults.Config`
  (`Test_Config_Terminal_Width_Reaches_Help`, `Test_Config_Title_Reaches_Help`,
  `Test_Config_Deprecated_Label_Reaches_Help`,
  `Test_Config_Builtin_Description_Reaches_Help`) now restore the whole
  `Config` record on every path: the mutation + render region is wrapped in an
  `exception ... when others => Config := Saved; raise;` handler, and the
  normal path restores `Config := Saved` immediately after the render (before
  any `Assert`). A failing assertion or a render error can no longer leak the
  override into the next test.
- **W3RE-R2 (P1)** — `Test_Config_Terminal_Width_Reaches_Help` is no longer
  vacuous: it adds a `verbose` option with a long description (enough to wrap
  at 45 columns and at 120), forces `Config.Terminal_Width := (Forced, 45)`,
  renders with the default width, and asserts (a) `Default_Help =
  Generate_Help (App, Width => 45)` and (b) `Default_Help /=
  Generate_Help (App, Width => 120)`. If the default width stops coming through
  `Resolved_Terminal_Width`/`Config.Terminal_Width` (e.g. hard-coded 80), the
  default render is no longer the 45-column render and (a) fails.
- **W3RE-R3 (P2)** — the four initialisation-only routine comments
  (`Test_Help_String_Defaults`, `Test_Error_String_Defaults`,
  `Test_Completion_Defaults`, `Test_Builtin_Command_Defaults`) now state that
  they verify `Config` INITIALISATION only and make no claim about consumers;
  the consumer claim is kept only next to the mutation-and-observation tests
  that discriminate it.

### Gate (raw)

1. `cd libs/cli/tests && alr build` — **Success**; no new warning (baseline
   12 `always_true` + 2 `can_only_be_false` unchanged).
2. `gmake test` — exit 0; cli 2060/2060, docgen 311/311, style 182/182,
   reflow 87/87, common 90/90, terminal 28/28 — 0 failed assertions, 0
   unexpected errors.
3. `run-all-backends.sh uxstring wide_wide_string` — `ok uxstring`,
   `ok wide_wide_string`.
4. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.
