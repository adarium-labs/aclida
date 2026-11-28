-------------------------------------------------------------------------------
--  Showcase App Args — Captured Handles + Categories + Env Variables
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Every command-line argument, option, flag and environment variable used by
--  the showcase application is declared here as a library-level constant
--  (FUNC-HCAA-001, ADR-0015 captured-handle pattern).  Handlers read the
--  parsed values through these handles without name- or index-based lookups.
--
--  Sections:
--
--    1. Category constants                — 2 option categories and 2 command
--                                            categories used by Set_Category.
--    2. Global options/flags (root)       — inherited by every subcommand.
--    3. `install`  subcommand handles     — exercises Integers / Floats /
--                                            Strings / Enumerations and an
--                                            env-bound option.
--    4. `remove`   subcommand handles     — variadic positional + flags +
--                                            deprecated flag.
--    5. `config get/set` handles          — nested-subcommand demonstration.
--    6. `tag`      subcommand handles     — Modular / Fixed_Point / String
--                                            built-in constraints (length,
--                                            charset, prefix, allowed-values).
--    7. `stats`    subcommand handles     — direct-mode variadic positional.
--    8. Standalone environment entities   — typed Environment_Variable AND a
--                                            presence-mode Boolean env var.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Completion;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Types.Constrained.Booleans;
with Showcase_App_Types;
with String_Types; use String_Types;

package Showcase_App_Args is

   pragma Elaborate_Body;

   package Args renames Aclida.CLI.Arguments;
   package Arity renames Aclida.CLI.Arity;
   package Comp renames Aclida.CLI.Completion;
   package T renames Showcase_App_Types;

   ---------------------------------------------------------------------------
   --  1. Categories (long-lived aliased constants, referenced via _Access)
   ---------------------------------------------------------------------------

   Network_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Network options"),
      Description => To_String_Type ("Settings that affect remote connectivity."));
   Network_Cat         : constant Args.Category_Access := Network_Cat_Storage'Access;

   Output_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Output options"),
      Description => To_String_Type ("Settings that affect how results are rendered."));
   Output_Cat         : constant Args.Category_Access := Output_Cat_Storage'Access;

   Lifecycle_Cmds_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Lifecycle commands"),
      Description => To_String_Type ("Install, remove and configure packages."));
   Lifecycle_Cmds         : constant Args.Category_Access := Lifecycle_Cmds_Storage'Access;

   Diagnostic_Cmds_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Diagnostic commands"),
      Description => To_String_Type ("Introspect, tag and inspect packages."));
   Diagnostic_Cmds         : constant Args.Category_Access := Diagnostic_Cmds_Storage'Access;

   ---------------------------------------------------------------------------
   --  2. Global (root) flags & options — inherited by every subcommand
   ---------------------------------------------------------------------------

   --  Mutually exclusive verbosity pair (constraint added at the root level).
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose diagnostics"),
        Category    => Output_Cat,
        Inheritable => True);

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("quiet"),
        Short_Name  => 'q',
        Description => To_String_Type ("Suppress all non-error output"),
        Category    => Output_Cat,
        Inheritable => True);

   Useless_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Short_Name    => 'u',
        Is_Deprecated => True,
        Description   => To_String_Type ("Useless flag to show deprecation without description"),
        Category      => Output_Cat,
        Inheritable   => True);

   --  Deprecated flag — shows up with a deprecation banner in help and usage.
   Use_Cache_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name           => To_String_Type ("use-cache"),
        Description         => To_String_Type ("Use the on-disk cache"),
        Is_Deprecated       => True,
        Deprecation_Message => To_String_Type ("on by default since 0.4.0 drop the flag"),
        Inheritable         => True,
        Default_Value       => True);

   --  Hidden flag — accepted on the command line but absent from help.
   Internal_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("internal"),
        Description => To_String_Type ("Reserved for internal use"),
        Hidden      => True,
        Inheritable => True);

   --  Counted flag (-d -d -d or -ddd ⇒ Get_Flag_Count = 3).  Repetition is an
   --  explicit occurrence policy (ADR-0029): without Occurrences => Repeatable
   --  a second -d is a usage error under the framework default (Single).
   Debug_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("debug"),
        Short_Name  => 'd',
        Description => To_String_Type ("Increase debug verbosity (repeat for more)"),
        Inheritable => True,
        No_Negation => True,
        Occurrences => Args.Repeatable);

   --  Global string option carrying both env binding and completion hint.
   Config_File_Opt : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Option
       (Long_Name       => To_String_Type ("config-file"),
        Short_Name      => 'c',
        Description     => To_String_Type ("Path to an alternate configuration file"),
        Category        => Output_Cat,
        Value_Hint      => Comp.File_Path,
        Env_Name        => To_String_Type ("SHOWCASE_CONFIG"),
        Env_Is_Explicit => True,
        Inheritable     => True);

   ---------------------------------------------------------------------------
   --  3. `install <package>` — full typed-option showcase
   ---------------------------------------------------------------------------

   --  Required positional argument: the package name.
   Install_Package_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to install"),
        Arity_In    => Args.Required_Single_Arity);

   --  Integer option with custom validator and Output category for help grouping.
   Install_Port_Opt : constant Args.Argument_Access :=
     T.Port_Numbers.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port"),
        Category    => Network_Cat,
        Default     => 8443);

   --  Float option with full range constraint advertised in help.
   Install_Timeout_Opt : constant Args.Argument_Access :=
     T.Timeout_Floats.Create_Option
       (Long_Name   => To_String_Type ("timeout"),
        Short_Name  => 't',
        Description => To_String_Type ("Connect timeout in seconds"),
        Category    => Network_Cat,
        Default     => 30.0);

   --  String option with hostname completion hint AND env binding via Env_Name.
   --  When SHOWCASE_HOST is set the parser uses it as the option value.
   Install_Host_Opt : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Option
       (Long_Name       => To_String_Type ("host"),
        Short_Name      => 'H',
        Description     => To_String_Type ("Registry hostname"),
        Category        => Network_Cat,
        Value_Hint      => Comp.Hostname,
        Env_Name        => To_String_Type ("SHOWCASE_HOST"),
        Env_Is_Explicit => True,
        Default         => To_String_Type ("registry.local"));

   --  Enumeration option — Output_Format default text — appears as text|json|yaml.
   --  Last_Wins supports the shell-alias override idiom: with
   --  `alias sci='showcase_app install --format json'`, `sci ada --format yaml`
   --  renders YAML instead of failing on the repeated option.
   Install_Format_Opt : constant Args.Argument_Access :=
     T.Output_Format_Enums.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Result output format"),
        Category    => Output_Cat,
        Occurrences => Args.Last_Wins,
        Default     => T.Text);

   --  Sensitive string option — value is redacted in error messages and logs.
   Install_Token_Opt : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("token"),
        Short_Name  => 'T',
        Description => To_String_Type ("API authentication token"),
        Category    => Network_Cat,
        Sensitive   => True);

   --  Repeatable option — one value per occurrence (default arity Exactly (1));
   --  each occurrence appends: `--tag stable -g lts` yields [stable, lts].
   Install_Extra_Tags_Opt : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("tag"),
        Short_Name  => 'g',
        Description => To_String_Type ("Additional tag (may be repeated)"),
        Category    => Output_Cat,
        Occurrences => Args.Repeatable);

   ---------------------------------------------------------------------------
   --  4. `remove [package ...]` — variadic positional + mutually-exclusive flags
   ---------------------------------------------------------------------------

   Remove_Packages_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("packages"),
        Description => To_String_Type ("One or more packages to remove"),
        Arity_In    => Arity.One_Plus);

   Remove_Force_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("force"),
        Short_Name  => 'F',
        Description => To_String_Type ("Skip confirmation and ignore dependents"));

   Remove_Dry_Run_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("dry-run"),
        Short_Name  => 'n',
        Description => To_String_Type ("Print the plan without removing anything"));

   ---------------------------------------------------------------------------
   --  5. `config get|set` — nested subcommand handles
   ---------------------------------------------------------------------------

   Config_Get_Key_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key"),
        Arity_In    => Args.Required_Single_Arity);

   Config_Set_Key_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key"),
        Arity_In    => Args.Required_Single_Arity);

   Config_Set_Value_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("value"),
        Description => To_String_Type ("Configuration value"),
        Sensitive   => True,
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  6. `tag` subcommand — Modular + Fixed_Point + String built-in constraints
   ---------------------------------------------------------------------------

   --  String positional with built-in constraints applied in showcase_app_args.adb
   --  (Length_In_Range, Allow_Only_Characters, Require_Prefix).
   Tag_Name_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("tag-name"),
        --  UTF-8 source text: decoded, not read as Latin-1 by To_String_Type
        Description =>
          Get_Value_Or
            (From_UTF_8 (String'("Tag identifier — lowercase ASCII, prefix 'svc-'")),
             To_String_Type ("Tag identifier - lowercase ASCII, prefix 'svc-'")),
        Arity_In    => Args.Required_Single_Arity);

   --  Modular checksum — accepts 0 .. 2**32 - 1.  Required option: omitting
   --  --checksum is a usage error.  A value from the command line, the
   --  environment or a value provider satisfies it; a declared default would not.
   Tag_Checksum_Opt : constant Args.Argument_Access :=
     T.Checksum_Modulars.Create_Option
       (Long_Name   => To_String_Type ("checksum"),
        Short_Name  => 'C',
        Description => To_String_Type ("CRC-32 of the tagged artefact"),
        Category    => Network_Cat,
        Required    => True);

   --  Fixed-point ratio — 0.0 .. 1.0 with 1/128 precision.
   Tag_Ratio_Opt : constant Args.Argument_Access :=
     T.Ratio_Fixed_Points.Create_Option
       (Long_Name   => To_String_Type ("ratio"),
        Short_Name  => 'r',
        Description => To_String_Type ("Completion ratio"),
        Category    => Output_Cat,
        Default     => T.Completion_Ratio (0.5));

   --  Enumeration positional argument — exactly one of text|json|yaml.
   Tag_Format_Arg : constant Args.Argument_Access :=
     T.Output_Format_Enums.Create_Argument
       (Name        => To_String_Type ("format"),
        Description => To_String_Type ("Rendering format for the printed tag"),
        Category    => Output_Cat,
        Arity_In    => Args.Optional_Single_Arity,
        Default     => T.Text);

   ---------------------------------------------------------------------------
   --  7. `stats <path>+` — direct-mode root subcommand
   ---------------------------------------------------------------------------

   Stats_Paths_Arg : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("paths"),
        Description => To_String_Type ("File-system paths to inspect (one or more)"),
        Arity_In    => Arity.One_Plus);

   ---------------------------------------------------------------------------
   --  8. Standalone environment-variable entities (Add_Environment_Variable)
   ---------------------------------------------------------------------------

   --  Standalone typed env var with default — appears in the "Environment variables"
   --  help section when Set_Env_Section_In_Help (Root, True) is called.
   Mirror_Url_Env : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Environment_Variable
       (Name        => To_String_Type ("SHOWCASE_MIRROR_URL"),
        Description => To_String_Type ("Optional mirror used when the primary registry is unreachable"),
        Default     => To_String_Type ("https://mirror.example/aclida"));

   --  Presence-based Boolean env var, NO_COLOR-style (presence => disable colour).
   --  A standalone variable is named verbatim: it is NOT prefixed by
   --  Set_Env_Prefix ("SHOWCASE"), so a well-known name such as NO_COLOR
   --  (https://no-color.org) is declared as is.
   No_Color_Env : constant Args.Argument_Access :=
     Aclida.CLI.Types.Constrained.Booleans.Create_Presence_Environment_Variable
       (Name           => To_String_Type ("NO_COLOR"),
        Presence_Means => False,
        Description    => To_String_Type ("If set (any value), disable coloured output"));

   --  Command-scoped standalone env var (FUNC-ENV-014): declared on the
   --  `config` group, read by `config`, `config get` and `config set` only.
   Config_Profile_Env : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Environment_Variable
       (Name        => To_String_Type ("SHOWCASE_CONFIG_PROFILE"),
        Description => To_String_Type ("Configuration profile read by the config commands"),
        Default     => To_String_Type ("default"));

   --  Non-inheritable (Inheritable => False at registration): documented on
   --  the `config` group alone, not on `config get` / `config set`.
   Config_Home_Env : constant Args.Argument_Access :=
     T.Strings_Pkg.Create_Environment_Variable
       (Name        => To_String_Type ("SHOWCASE_CONFIG_HOME"),
        Description => To_String_Type ("Directory holding the configuration files of the config group"));

   ---------------------------------------------------------------------------
   --  9. Command shortcuts (FUNC-SHELL-011)
   ---------------------------------------------------------------------------
   --
   --  Static in-memory shortcut provider seeded by the main procedure at
   --  start-up.  Placement here (rather than inside main's declarative
   --  part) satisfies the ADR-0015 captured-handle accessibility contract:
   --  Register_Shortcut_Provider stores a class-wide access value, so the
   --  underlying object MUST outlive the root command.

   Shortcut_Provider : aliased Aclida.CLI.Shortcuts.Static_Shortcut_Provider :=
     Aclida.CLI.Shortcuts.Make (To_String_Type ("showcase_app.static"));

   --  Non-owning reference passed to Register_Shortcut_Provider and to
   --  Register_Builtin_Shortcut_Command.
   Shortcut_Provider_Ref : constant Aclida.CLI.Shortcuts.Shortcut_Provider_Access := Shortcut_Provider'Access;

end Showcase_App_Args;
