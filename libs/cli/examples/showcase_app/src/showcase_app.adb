-------------------------------------------------------------------------------
--  Showcase App — Exhaustive Aclida Framework Demonstration
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This main procedure assembles a complete Aclida application that exercises
--  every public surface of the framework in one place.  Each numbered section
--  corresponds to a framework feature group.
--
--  No Aclida.Defaults setting, per-root help layout/palette or suggestion
--  policy is changed — the rendered help text and error messages use the
--  stock framework defaults.
--
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;

with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Hooks;
with Aclida.CLI.I18n; use Aclida.CLI.I18n;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;

with String_Types; use String_Types;

with Showcase_App_Args;
with Showcase_App_Handlers;
with Showcase_App_I18n;
with Showcase_App_Types;

procedure Showcase_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Args renames Aclida.CLI.Arguments;
   package Cmd renames Aclida.CLI.Command;
   package Cmd_Options renames Aclida.CLI.Command.Options;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package Prereqs renames Aclida.CLI.Prerequisites;
   package Hks renames Aclida.CLI.Hooks;
   package I18n renames Aclida.CLI.I18n;
   package A renames Showcase_App_Args;
   package H renames Showcase_App_Handlers;
   package T renames Showcase_App_Types;
   package Format_Enums renames T.Output_Format_Enums;

   --  Local convenience: convert a Flag_Access to the polymorphic
   --  Argument_Access expected by the constraint API.
   function As_Arg (F : Args.Flag_Access) return Args.Argument_Access
   is (Args.To_Argument_Access (F));

   ---------------------------------------------------------------------------
   --  Root command (Normal mode by default)
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("showcase_app"),
        Description => To_String_Type ("Showcase of every Aclida CLI feature"),
        Handler     => H.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommand value objects (constructed via Make_Command / Make_Direct_Command)
   ---------------------------------------------------------------------------

   Install_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("install"), Description => To_String_Type ("Install a package from the registry"));

   Remove_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("remove"), Description => To_String_Type ("Remove one or more installed packages"));

   --  Parent command for nested subcommands (`config get` / `config set`).
   --  Hybrid mode: subcommands are tried first, unmatched tokens fall
   --  through to the positional list (FUNC-CMD-007).
   Config_Cmd : Cmd.Command :=
     Cmd.Make_Hybrid_Command
       (Name => To_String_Type ("config"), Description => To_String_Type ("Inspect or modify configuration keys"));

   Config_Get_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("get"), Description => To_String_Type ("Print a configuration value"));

   Config_Set_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("set"), Description => To_String_Type ("Update a configuration value"));

   Tag_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("tag"), Description => To_String_Type ("Apply a typed label to a build artefact"));

   --  Direct-mode subcommand: every positional token goes to the handler.
   Stats_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (Name        => To_String_Type ("stats"),
        Description => To_String_Type ("Show filesystem statistics for one or more paths"));

   --  Hidden command — accepted but never shown in help.
   Debug_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("_debug"), Description => To_String_Type ("Internal diagnostics"));

   Install_Id    : Cmd.Command_Id;
   Remove_Id     : Cmd.Command_Id;
   Config_Id     : Cmd.Command_Id;
   Config_Get_Id : Cmd.Command_Id;
   Config_Set_Id : Cmd.Command_Id;
   Tag_Id        : Cmd.Command_Id;
   Stats_Id      : Cmd.Command_Id;
   Debug_Id      : Cmd.Command_Id;

   --  Help-only topics (HELP-TOPICS / REQ-TOPIC-001) - declared via
   --  Make_Topic (REQ-TOPIC-003), registered like any subcommand but with
   --  no handler: dispatching one prints its free-form Long_Description
   --  as raw text (REQ-TOPIC-004) and help lists them under "Topics:".
   Concepts_Topic : Cmd.Command :=
     Cmd.Make_Topic
       (Name             => To_String_Type ("concepts"),
        Description      => To_String_Type ("Background reading on the domain model"),
        Long_Description =>
          To_String_Type
            ("CONCEPTS - the showcase domain model"
             & ASCII.LF
             & ASCII.LF
             & "showcase_app simulates a toy package registry.  Packages live in a"
             & ASCII.LF
             & "central registry: installing a package downloads its artefacts to the"
             & ASCII.LF
             & "local cache, removing a package deletes them again."
             & ASCII.LF
             & ASCII.LF
             & "Build artefacts can carry typed labels: the tag command attaches a"
             & ASCII.LF
             & "modular checksum, a fixed-point ratio and a format discriminant to an"
             & ASCII.LF
             & "artefact name, exercising the constrained-type system."
             & ASCII.LF
             & ASCII.LF
             & "See also: the recipes topic for step-by-step walkthroughs."));

   Recipes_Topic : Cmd.Command :=
     Cmd.Make_Topic
       (Name             => To_String_Type ("recipes"),
        Description      => To_String_Type ("Step-by-step task walkthroughs"),
        Long_Description =>
          To_String_Type
            ("RECIPES - step-by-step task walkthroughs"
             & ASCII.LF
             & ASCII.LF
             & "Recipe: install from a private mirror"
             & ASCII.LF
             & "  1. Export SHOWCASE_MIRROR_URL (or pass --host on the command line)."
             & ASCII.LF
             & "  2. Run: showcase_app install ada --port 8443 --host repo.example.com"
             & ASCII.LF
             & "  3. Verify: showcase_app config get database.url"
             & ASCII.LF
             & ASCII.LF
             & "Recipe: audit what runs"
             & ASCII.LF
             & "  1. Run any command with --verbose to see the audit trail."
             & ASCII.LF
             & "  2. Inspect shortcuts with: showcase_app shortcut list"
             & ASCII.LF
             & ASCII.LF
             & "See also: the concepts topic for the underlying domain model."));

   Exit_Status : Root.Exit_Code;

   --  Demo traces go to standard error, so standard output stays clean for
   --  the machine-readable subcommands (__dump-registry, __complete).
   procedure Put_Demo_Line (Line : String);
   procedure Put_Demo_Line (Line : String) is
   begin
      Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, Line);
   end Put_Demo_Line;

begin
   ---------------------------------------------------------------------------
   --  1. Application metadata + epilogue + env prefix + extensible metadata
   ---------------------------------------------------------------------------

   Root.Set_Version (App, To_String_Type ("0.1.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));
   Root.Add_Author (App, To_String_Type ("Aclida Showcase Team"));

   Root.Set_Long_Description
     (App,
      To_String_Type
        ("showcase_app is a synthetic command-line tool whose only purpose is to"
         & ASCII.LF
         & "exercise every public feature of the Aclida CLI framework"
         & " in a single example."));

   Root.Set_Epilogue
     (App,
      To_String_Type
        ("Examples:"
         & ASCII.LF
         & "  showcase_app install ada --port 8443 --host repo.example.com --format json --token s3cr3t"
         & ASCII.LF
         & "  showcase_app remove pkg-a pkg-b --force"
         & ASCII.LF
         & "  showcase_app config set database.url postgres://db.example/aclida"
         & ASCII.LF
         & "  showcase_app tag svc-backend --ratio 0.75 --checksum 0xDEADBEEF json"
         & ASCII.LF
         & "  SHOWCASE_HOST=repo.local showcase_app install ada"
         & ASCII.LF
         & ASCII.LF
         & "Documentation: https://example.com/showcase_app"));

   --  Application-level env-var prefix — every option becomes auto-bound to
   --  SHOWCASE_<UPPER_LONG_NAME> unless Set_Env_Name was supplied explicitly.
   Root.Set_Env_Prefix (App, To_String_Type ("SHOWCASE"));

   --  Render the "Environment variables:" section in help (FUNC-HELP-010).
   Root.Set_Env_Section_In_Help (App, True);

   --  Extensible metadata key-value store (e.g. for plugins or telemetry).
   Root.Set_Metadata (App, To_String_Type ("homepage"), To_String_Type ("https://example.com/showcase_app"));
   Root.Set_Metadata (App, To_String_Type ("license"), To_String_Type ("Apache-2.0 WITH LLVM-exception"));

   ---------------------------------------------------------------------------
   --  2. Conflict-resolution strategy when option names collide across levels
   ---------------------------------------------------------------------------
   Root.Set_Conflict_Strategy (App, Cmd_Options.Local_Priority);

   ---------------------------------------------------------------------------
   --  3. Configure enum representations for Output_Format
   --     ('Text' / 'Json' / 'Yaml'  →  user-facing 'text' / 'json' / 'yaml').
   --     This is package-instantiation state, not a per-root framework
   --     setting — the framework defaults remain untouched.
   ---------------------------------------------------------------------------
   Format_Enums.Configure_Representation (Prefix => Empty_String, Suffix => Empty_String, Separator => '-');
   Format_Enums.Set_Value_Representation (T.Text, To_String_Type ("text"));
   Format_Enums.Set_Value_Representation (T.Json, To_String_Type ("json"));
   Format_Enums.Set_Value_Representation (T.Yaml, To_String_Type ("yaml"));
   --  Also accept "yml" as an alias for the YAML value (FUNC-CE-001).
   Format_Enums.Add_Alias_For (A.Install_Format_Opt, T.Yaml, To_String_Type ("yml"));
   --  Attach per-value help descriptions (FUNC-CE-002). These appear in --help
   --  as an aligned list under "Allowed:". 'Yaml' is left undescribed on purpose
   --  to show that undescribed values are still listed (empty description).
   Format_Enums.Set_Value_Description (T.Text, To_String_Type ("Human-readable plain text"));
   Format_Enums.Set_Value_Description (T.Json, To_String_Type ("Machine-readable JSON document"));

   ---------------------------------------------------------------------------
   --  4. Global (root) flags & options — inherited by every subcommand
   ---------------------------------------------------------------------------

   Root.Add_Flag (App, A.Verbose_Flag);
   Root.Add_Flag (App, A.Quiet_Flag);
   Root.Add_Flag (App, A.Debug_Flag);
   Root.Add_Flag (App, A.Useless_Flag);    --  deprecated
   Root.Add_Flag (App, A.Use_Cache_Flag);  --  deprecated with message
   Root.Add_Flag (App, A.Internal_Flag);   --  hidden
   Root.Add_Option (App, A.Config_File_Opt);

   ---------------------------------------------------------------------------
   --  5. Standalone environment-variable entities
   ---------------------------------------------------------------------------

   Root.Add_Environment_Variable (App, A.Mirror_Url_Env);
   Root.Add_Environment_Variable (App, A.No_Color_Env);

   ---------------------------------------------------------------------------
   --  6. Per-command prerequisites — declared on the Command VALUE BEFORE
   --     Add_Subcommand, because registration takes a copy.
   ---------------------------------------------------------------------------

   Cmd.Add_Prerequisite
     (Stats_Cmd,
      Prereqs.Require_Directory
        (Path => To_String_Type ("/tmp"), Message => To_String_Type ("/tmp must exist before computing stats")));

   Cmd.Add_Prerequisite
     (Stats_Cmd,
      Prereqs.Require_Environment
        (Variable_Name => To_String_Type ("HOME"), Message => To_String_Type ("HOME must be set in the environment")));

   --  Mark the hidden command as hidden BEFORE registration.
   Cmd.Set_Hidden (Debug_Cmd, True);

   ---------------------------------------------------------------------------
   --  7. Subcommands — install / remove / config (with nested get & set) /
   --                   tag / stats / hidden _debug
   ---------------------------------------------------------------------------

   --  install (Lifecycle category)
   Root.Add_Subcommand (App, Install_Cmd, Install_Id, H.Handle_Install'Access);
   Root.Set_Category (App, Install_Id, A.Lifecycle_Cmds);
   Root.Add_Argument (App, Install_Id, A.Install_Package_Arg);
   Root.Add_Option (App, Install_Id, A.Install_Port_Opt);
   Root.Add_Option (App, Install_Id, A.Install_Timeout_Opt);
   Root.Add_Option (App, Install_Id, A.Install_Host_Opt);
   Root.Add_Option (App, Install_Id, A.Install_Format_Opt);
   Root.Add_Option (App, Install_Id, A.Install_Token_Opt);
   Root.Add_Option (App, Install_Id, A.Install_Extra_Tags_Opt);

   --  remove (Lifecycle category)
   Root.Add_Subcommand (App, Remove_Cmd, Remove_Id, H.Handle_Remove'Access);
   Root.Set_Category (App, Remove_Id, A.Lifecycle_Cmds);
   Root.Add_Argument (App, Remove_Id, A.Remove_Packages_Arg);
   Root.Add_Flag (App, Remove_Id, A.Remove_Force_Flag);
   Root.Add_Flag (App, Remove_Id, A.Remove_Dry_Run_Flag);

   --  config (parent — Lifecycle category)
   Root.Add_Subcommand (App, Config_Cmd, Config_Id, null);
   Root.Set_Category (App, Config_Id, A.Lifecycle_Cmds);

   --  Command-scoped standalone env vars (FUNC-ENV-014): the profile reaches
   --  `config` and its sub-commands; the home directory stays on `config`.
   Root.Add_Environment_Variable (App, Config_Id, A.Config_Profile_Env);
   Root.Add_Environment_Variable (App, Config_Id, A.Config_Home_Env, Inheritable => False);

   --  config get — nested under Config_Id
   Root.Add_Subcommand (App, Config_Id, Config_Get_Cmd, Config_Get_Id, H.Handle_Config_Get'Access);
   Root.Add_Argument (App, Config_Get_Id, A.Config_Get_Key_Arg);

   --  config set — nested under Config_Id
   Root.Add_Subcommand (App, Config_Id, Config_Set_Cmd, Config_Set_Id, H.Handle_Config_Set'Access);
   Root.Add_Argument (App, Config_Set_Id, A.Config_Set_Key_Arg);
   Root.Add_Argument (App, Config_Set_Id, A.Config_Set_Value_Arg);

   --  tag (Diagnostic category) — modular + fixed-point + constrained string
   Root.Add_Subcommand (App, Tag_Cmd, Tag_Id, H.Handle_Tag'Access);
   Root.Set_Category (App, Tag_Id, A.Diagnostic_Cmds);
   Root.Add_Argument (App, Tag_Id, A.Tag_Name_Arg);
   Root.Add_Argument (App, Tag_Id, A.Tag_Format_Arg);
   Root.Add_Option (App, Tag_Id, A.Tag_Checksum_Opt);
   Root.Add_Option (App, Tag_Id, A.Tag_Ratio_Opt);

   --  stats (Diagnostic category, Direct mode — every positional is a value)
   --  Prerequisites set on Stats_Cmd above are carried into the registry.
   Root.Add_Subcommand (App, Stats_Cmd, Stats_Id, H.Handle_Stats'Access);
   Root.Set_Category (App, Stats_Id, A.Diagnostic_Cmds);
   Root.Add_Argument (App, Stats_Id, A.Stats_Paths_Arg);

   --  _debug (hidden command — accepted, never shown in help)
   Root.Add_Subcommand (App, Debug_Cmd, Debug_Id, H.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  7.25 Help topics (HELP-TOPICS / REQ-TOPIC-001..004)
   --
   --  Topics are registered through the normal Add_Subcommand API with NO
   --  handler: the parameterless overload (REQ-TOPIC-003).  They appear
   --  under a "Topics:" heading in help (Section_Topics, REQ-TOPIC-005/006),
   --  and dispatching one (e.g. `showcase_app concepts` or
   --  `showcase_app help recipes`) prints its Long_Description as raw text
   --  and exits successfully (REQ-TOPIC-004, REQ-TOPIC-007).
   ---------------------------------------------------------------------------

   Root.Add_Subcommand (App, Concepts_Topic);
   Root.Add_Subcommand (App, Recipes_Topic);

   ---------------------------------------------------------------------------
   --  7.5 Declared exit codes (EXIT-CODE-DECLARATION / REQ-EXIT-002, -004, -005)
   --
   --  Exit codes are declared per command and surface in help as an
   --  "Exit status:" section (Section_Exit_Codes).  Codes describe the
   --  handler's failure contract: the handler reports failures via
   --  Aclida.CLI.Context.Request_Exit / Set_Exit_Code, and Run propagates
   --  the requested code unchanged.  Names align with the OpenCLI pivot
   --  example (existing/spec-cli/examples/aclida-showcase.yaml).
   --
   --  NOTE: placed AFTER every Add_Subcommand registration so each Id is
   --  valid (declarations resolve against the registry via Command_Id).
   ---------------------------------------------------------------------------

   --  Root: install the conventional plain bundle.  The framework reserves
   --  0/1/2/3/4 (llr_7_exit_codes.16): 2 is the framework's usage-error
   --  code (Exit_Usage_Error), not EX_USAGE (64), and is supplied by the
   --  bundle, not redeclared.
   Root.Set_Exit_Code_Style (App, Cmd.Style_Plain);

   --  install: conventional 0/1/2/3/4 plus 69
   Root.Set_Exit_Code_Style (App, Install_Id, Cmd.Style_Plain);
   Root.Add_Exit_Code (App, Install_Id, 69, To_String_Type ("Registry unavailable (EX_UNAVAILABLE)"));

   --  remove: conventional 0/1/2/3/4 plus 66
   Root.Set_Exit_Code_Style (App, Remove_Id, Cmd.Style_Plain);
   Root.Add_Exit_Code (App, Remove_Id, 66, To_String_Type ("Package not found (EX_NOINPUT)"));

   --  config get: conventional 0/1/2/3/4 plus 67
   Root.Set_Exit_Code_Style (App, Config_Get_Id, Cmd.Style_Plain);
   Root.Add_Exit_Code (App, Config_Get_Id, 67, To_String_Type ("Key not found (EX_NOTFOUND)"));

   ---------------------------------------------------------------------------
   --  7.9 Documentation facts (ADR-0035): carried by the registry dump,
   --  rendered by aclida-doc into the man and Markdown pages (the --help
   --  output does not show them).
   ---------------------------------------------------------------------------

   Root.Set_License
     (App,
      Name       => To_String_Type ("Apache License 2.0 with LLVM Exception"),
      Identifier => To_String_Type ("Apache-2.0 WITH LLVM-exception"),
      Url        => To_String_Type ("https://spdx.org/licenses/LLVM-exception.html"));
   Root.Set_Contact
     (App,
      Name  => To_String_Type ("Aclida maintainers"),
      Url   => To_String_Type ("https://example.com/showcase_app"),
      Email => To_String_Type ("maintainers@example.com"));
   Root.Set_Man_Manual (App, To_String_Type ("Aclida Showcase"));
   Root.Add_See_Also (App, Root.Get_Command_Id (App), To_String_Type ("aclida"), 7);
   Root.Add_File
     (App,
      Root.Get_Command_Id (App),
      To_String_Type ("$XDG_CONFIG_HOME/showcase_app/config.toml"),
      To_String_Type ("Default configuration read at start-up (override with --config-file)"));
   Root.Add_Standard
     (App,
      Root.Get_Command_Id (App),
      To_String_Type ("Utility argument syntax follows POSIX.1-2017 sections 12.1 and 12.2."));
   Root.Add_Custom_Section
     (App,
      Root.Get_Command_Id (App),
      To_String_Type ("DIAGNOSTICS"),
      To_String_Type ("Errors name the offending argument and point at it on the command line; usage errors exit 2."));
   Root.Set_Bugs (App, Install_Id, To_String_Type ("Report bugs at https://example.com/showcase_app/issues."));
   Root.Set_History (App, Install_Id, To_String_Type ("The install command first appeared in showcase_app 0.1.0."));

   ---------------------------------------------------------------------------
   --  8. Constraints (typed-rule API)
   ---------------------------------------------------------------------------

   --  A constraint is declared on the command it concerns (FUNC-VAL-017,
   --  ADR-0034): it is evaluated on that command and, when inheritable (the
   --  default), on its descendants; the other commands are not affected.
   --  A root-level rule is global.  Every rule is documented by the
   --  CONSTRAINTS section of the man pages and the Constraints section of the
   --  Markdown pages of the commands in its scope (REQ-MAN-012, REQ-MKDN-008).

   --  Root-level: --verbose and --quiet cannot be combined.
   Root.Add_Constraint (App, TR.Mutually_Exclusive ([As_Arg (A.Verbose_Flag), As_Arg (A.Quiet_Flag)]));

   --  `remove` needs exactly one mode: --force or --dry-run (also rules out
   --  the two together).  Not inheritable: it concerns `remove` alone.
   Root.Add_Constraint
     (App,
      Remove_Id,
      TR.Exactly_One ([As_Arg (A.Remove_Force_Flag), As_Arg (A.Remove_Dry_Run_Flag)]),
      Inheritable => False);

   --  When the user picks --format=json, also require --token to be supplied
   --  (illustrates a value-driven typed constraint on an enumeration option).
   Root.Add_Constraint
     (App,
      Install_Id,
      Format_Enums.When_Value_Requires
        (Option_Instance => A.Install_Format_Opt, Value => T.Json, Required_Args => [A.Install_Token_Opt]));

   --  Privileged ports (< 1024) forbid the inherited, deprecated --use-cache flag.
   Root.Add_Constraint
     (App,
      Install_Id,
      T.Port_Numbers.When_Less_Than_Forbids
        (Option_Instance => A.Install_Port_Opt, Threshold => 1024, Forbidden_Args => [As_Arg (A.Use_Cache_Flag)]));

   --  Relationship constraints (every one holds when its source is absent, so
   --  the sample sessions are unaffected).

   --  Credentials are only sent to an explicit registry endpoint.
   Root.Add_Constraint (App, Install_Id, TR.Requires (A.Install_Token_Opt, [A.Install_Host_Opt, A.Install_Port_Opt]));

   --  A completion ratio is only meaningful for a checksummed artefact.
   Root.Add_Constraint (App, Tag_Id, TR.Implies (A.Tag_Ratio_Opt, A.Tag_Checksum_Opt));

   --  The on-disk cache has no connect timeout.
   Root.Add_Constraint (App, Install_Id, TR.Conflicts (A.Install_Timeout_Opt, As_Arg (A.Use_Cache_Flag)));

   --  The reserved internal flag implies quiet output.  --internal is hidden:
   --  a constraint that names a hidden option is documented nowhere.
   Root.Add_Constraint (App, TR.Implies (As_Arg (A.Internal_Flag), As_Arg (A.Quiet_Flag)));

   --  A generic rule (kind "rule") reported as a warning, with an id and a
   --  custom message: the deprecated flag asks for quiet output to stay off.
   Root.Add_Constraint
     (App,
      Rules.As_Warning
        (Rules.With_Id
           (Rules.Rule
              (Cond    => Conds.Present (As_Arg (A.Use_Cache_Flag)),
               Eff     => Effects.Must_Not_Have ([As_Arg (A.Quiet_Flag)]),
               Message => To_String_Type ("--use-cache is deprecated and is ignored together with --quiet")),
            To_String_Type ("legacy-cache"))));

   --  Note (pivot alignment): the supplementary relational constraints of
   --  the OpenCLI pivot showcase that have no counterpart here are
   --  documented in the pivot document only.

   ---------------------------------------------------------------------------
   --  9. Hooks (named hook-point system)
   ---------------------------------------------------------------------------
   --
   --  Every named hook point is exercised so the rendered documentation shows
   --  the full extension surface (mirror of the pivot showcase document).

   --  Global On_Initialize: application-level setup, before parsing.
   Root.Register_Global_Hook (App, Hks.On_Initialize, H.Setup_Audit_Log'Access, 50);

   --  Global On_Pre_Parse: argv-level shortcut expansion before lexing.
   Root.Register_Global_Hook (App, Hks.On_Pre_Parse, H.Expand_Shortcuts_Pre_Parse'Access, 10);

   --  Global On_Parse_Error: lexer/parser diagnostics.
   Root.Register_Global_Hook (App, Hks.On_Parse_Error, H.Report_Parse_Error'Access, 30);

   --  Global On_Validation_Success / Failure: typed-rule outcome reporting.
   Root.Register_Global_Hook (App, Hks.On_Validation_Success, H.Log_Validation_Success'Access, 40);
   Root.Register_Global_Hook (App, Hks.On_Validation_Failure, H.Render_Validation_Failure'Access, 40);

   --  Global On_Command_Not_Found: nearest-command suggestion surface.
   Root.Register_Global_Hook (App, Hks.On_Command_Not_Found, H.Suggest_Command_On_Not_Found'Access, 60);

   --  Global On_Pre_Handler hook: log the command path before any handler runs.
   Root.Register_Global_Hook
     (App, Hook_Point => Hks.On_Pre_Handler, Hook => H.Log_Before_Handler'Access, Priority => 50);

   --  Global On_Finalize: guaranteed teardown, flush the audit log.
   Root.Register_Global_Hook (App, Hks.On_Finalize, H.Flush_Audit_Log'Access, 50);

   --  Per-command On_Post_Handler hook (attached to `install`).
   Root.Register_Hook
     (App,
      Hook_Point => Hks.On_Post_Handler,
      Hook       => H.Install_Audit_Hook'Access,
      Command_Id => Install_Id,
      Priority   => 100);

   --  Per-command On_Post_Parse hook (attached to `install`): fold
   --  delimiter-separated --tag values into the tagged set.
   Root.Register_Hook
     (App,
      Hook_Point => Hks.On_Post_Parse,
      Hook       => H.Install_Fold_Tags'Access,
      Command_Id => Install_Id,
      Priority   => 150);

   pragma Unreferenced (Remove_Id, Config_Get_Id, Config_Set_Id, Tag_Id, Stats_Id, Debug_Id);

   ---------------------------------------------------------------------------
   --  10. Command shortcuts (argv token expansion) — FUNC-SHELL-011
   ---------------------------------------------------------------------------
   --
   --  Enable per-Root_Command shortcut expansion, seed the library-level
   --  Static provider with two shortcuts (`cg` -> `config get`,
   --  `set-host` -> `config set host`), register it on Root, and wire the
   --  built-in `shortcut add | remove | list` subcommand tree onto the same
   --  provider.
   --
   --  Users can then run:
   --    ./bin/showcase_app cg database.url     --  argv rewritten to `config get database.url`
   --    ./bin/showcase_app set-host repo.local --  argv rewritten to `config set host repo.local`
   --    ./bin/showcase_app shortcut list       --  enumerate every registered shortcut
   --    ./bin/showcase_app shortcut add greet install
   --    ./bin/showcase_app shortcut remove cg
   --  The Static provider is in-memory: `shortcut add` / `remove` only affect
   --  the current process (a later `shortcut remove greet` fails, exit 1).

   Root.Enable_Shortcuts (App);

   declare
      package Shr renames Aclida.CLI.Shortcuts;
      Exp_Cg       : Shr.Token_Vector := Shr.Empty_Tokens;
      Exp_Set_Host : Shr.Token_Vector := Shr.Empty_Tokens;
      Add_R        : Shr.Result_Type := Shr.Make_Success;
   begin
      Shr.Append (Exp_Cg, To_String_Type ("config"));
      Shr.Append (Exp_Cg, To_String_Type ("get"));
      Shr.Add (A.Shortcut_Provider, To_String_Type ("cg"), Exp_Cg, Add_R);

      Shr.Append (Exp_Set_Host, To_String_Type ("config"));
      Shr.Append (Exp_Set_Host, To_String_Type ("set"));
      Shr.Append (Exp_Set_Host, To_String_Type ("host"));
      Shr.Add (A.Shortcut_Provider, To_String_Type ("set-host"), Exp_Set_Host, Add_R);
   end;

   declare
      package Shr renames Aclida.CLI.Shortcuts;
      Reg_R : Shr.Result_Type := Shr.Make_Success;
      Reg_O : Aclida.CLI.Callback_Outcome.Outcome;
   begin
      Root.Register_Shortcut_Provider (App, A.Shortcut_Provider_Ref, Reg_R, Reg_O);
      pragma Assert (Aclida.CLI.Callback_Outcome.Is_Ok (Reg_O));
      pragma Assert (Shr.Is_Success (Reg_R));
   end;

   Root.Register_Builtin_Shortcut_Command (App, A.Shortcut_Provider_Ref);

   ---------------------------------------------------------------------------
   --  11. I18N demo (I18N-LOCALIZATION / FUNC-I18N-003, FUNC-I18N-004)
   --
   --  Optional translation-seam demonstration, kept fully self-contained:
   --  a tiny French stub catalog (Showcase_App_I18n) is installed as the
   --  root command's translation callback, the seam is consulted directly
   --  through Aclida.CLI.I18n.Translate, and both the callback and the
   --  locale override are cleared again before Run — so the example's
   --  primary help/error output stays stock en-US.  Delete this section
   --  (and the Showcase_App_I18n unit) for the pre-I18N behaviour, byte
   --  for byte.
   ---------------------------------------------------------------------------

   --  Root-level install (FUNC-I18N-003, builder pattern, like every
   --  Set_* above).  The callback is declared at library level — the
   --  captured-handle discipline (ADR-0015) requires it to outlive the
   --  root command.  Get_Translation_Function returns the stored handle
   --  (null when cleared).
   Root.Set_Translation_Function (App, Showcase_App_I18n.French_Translate'Access);
   Root.Set_Locale (App, To_String_Type ("fr"));

   Put_Demo_Line ("--- i18n demo: French stub seam (FUNC-I18N-003/004) ---");

   --  Locale metadata (FUNC-I18N-002): the explicit override wins over
   --  environment detection and is readable at any time — but it is
   --  NEVER passed to the callback.  Normalize_Locale is the pure
   --  primary-subtag helper ("C"/"POSIX" -> "").
   Put_Demo_Line ("root locale override : " & To_Latin_1 (Root.Get_Locale (App)));
   Put_Demo_Line
     ("Normalize_Locale     : 'fr_FR.UTF-8' -> '"
      & To_Latin_1 (I18n.Normalize_Locale (To_String_Type ("fr_FR.UTF-8")))
      & "', 'C' -> '"
      & To_Latin_1 (I18n.Normalize_Locale (To_String_Type ("C")))
      & "'");

   --  Self-contained seam consult: Root_Command activates the process-wide
   --  seam at Run/Generate_Help entry (so a normal application never calls
   --  Activate itself); a standalone demo activates it directly.  All
   --  framework translation traffic flows through the single consultation
   --  point I18n.Translate.
   I18n.Activate (Showcase_App_I18n.French_Translate'Access, Root.Get_Locale (App));

   --  (1) Simple message — application-owned msgid, plain gettext lookup.
   Put_Demo_Line
     ("simple               : "
      & To_Latin_1
          (I18n.Translate
             (I18n.Translation_Request'
                (Kind   => I18n.Message_Simple,
                 Msgid  => To_String_Type ("Install a package from the registry"),
                 others => <>))));

   --  (2) Contextual message — msgctxt disambiguates framework-owned
   --  labels (pgettext(msgctxt, msgid)).
   Put_Demo_Line
     ("contextual           : "
      & To_Latin_1
          (I18n.Translate
             (I18n.Translation_Request'
                (Kind    => Message_Contextual,
                 Msgid   => To_String_Type ("Usage:"),
                 Msgctxt => To_String_Type ("usage-prefix"),
                 others  => <>))));

   --  (3) Parameterized message — the parameters travel AS-IS in the
   --  fixed documented per-msgid order (FUNC-I18N-004); expanding the
   --  "{0}" slot is the host's job (done inside the callback).
   Put_Demo_Line
     ("parameterized        : "
      & To_Latin_1
          (I18n.Translate
             (I18n.Translation_Request'
                (Kind        => Message_Contextual,
                 Msgid       => To_String_Type ("a similar command exists: '{0}'"),
                 Msgctxt     => To_String_Type ("help"),
                 Params      => [1 => To_String_Type ("install"), others => <>],
                 Param_Count => 1,
                 others      => <>))));

   --  (4) Untranslated msgid — a gettext host returns the msgid verbatim;
   --  the framework renders that result unchanged (identity fallback).
   Put_Demo_Line
     ("untranslated msgid   : "
      & To_Latin_1
          (I18n.Translate
             (I18n.Translation_Request'
                (Kind   => I18n.Message_Simple,
                 Msgid  => To_String_Type ("Remove one or more installed packages"),
                 others => <>))));

   Put_Demo_Line
     ("seam active/locale   : "
      & Boolean'Image (I18n.Active_Translation_Installed)
      & " / '"
      & To_Latin_1 (I18n.Get_Active_Locale)
      & "'");

   --  Teardown: restore the identity mapping (byte-identical default,
   --  FUNC-I18N-003) and drop the locale override ("" = clear the
   --  override and re-detect from LC_ALL > LC_MESSAGES > LANG,
   --  FUNC-I18N-002) so Run below behaves exactly as before the demo.
   I18n.Deactivate;
   Root.Clear_Translation_Function (App);
   Root.Set_Locale (App, Empty_String);
   Put_Demo_Line
     ("after clear/detect   : seam="
      & Boolean'Image (I18n.Active_Translation_Installed)
      & " locale='"
      & To_Latin_1 (Root.Get_Locale (App))
      & "'");

   ---------------------------------------------------------------------------
   --  12. Run — dispatches help / version / completion / handler
   ---------------------------------------------------------------------------

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Showcase_App;
