-------------------------------------------------------------------------------
--  Doc Producer Demo Args — Captured Handles for the Documentation Producer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Every command-line argument, option and flag used by doc_producer_demo is
--  declared here as a library-level constant (FUNC-HCAA-001, ADR-0015
--  captured-handle pattern).  This app exists to BE EXPORTED: its registry is
--  dumped via `__dump-registry` and rendered to man pages by the external
--  `aclida-doc` tool (MAN-PAGE-GEN, REQ-MAN-006), so each handle below is
--  chosen to land a specific doc-relevant facet in the dump document:
--
--    Log_Level_Opt         prefix-derived env binding   (DOCGEN_LOG_LEVEL)
--    Config_File_Opt       explicit env binding         (DOCPROD_CONFIG)
--    Token_Opt             sensitive env binding        (DOCGEN_TOKEN)
--    Profile_Opt           default value + per-option category
--    Use_Legacy_Cache_Flag deprecated with message
--    Internal_Census_Flag  hidden (never documented by the man pages)
--    Config_Store_Opt      parent-option inheritance for config get/set
--    Collect_Paths_Arg     variadic positional (One_Plus)
--    Serve_Open_Opt        optional-value option (implicit value "system")
--    Serve_Title_Opt       display-only default hint (Default_Hint)
--    Collect_Exclude_Opt   repeatable option (Occurrences => Repeatable) with a
--                          two-value default (x-aclida-default array)
--                          and the delimiters ',' and ';' (Delimiters)
--    Serve_Docroot_Arg     optional positional: default value + category
--    Serve_Index_Arg       optional positional: deprecated with message
--    Config_Set_Value_Arg  sensitive positional
--    Sync_Token_Env        required + sensitive + allow-empty standalone variable
--    Sync_Region_Env       categorised standalone variable with a default
--
--  All root-level handles keep Inheritable => True (the default) so every
--  subcommand page rendered by aclida-doc shows the "OPTIONS INHERITED FROM
--  PARENT COMMANDS" subsection with data (FUNC-MAN-026).
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Doc_Producer_Demo_Args is

   package Args renames Aclida.CLI.Arguments;
   package Arity renames Aclida.CLI.Arity;
   package Strings_Pkg is new Aclida.CLI.Types.Constrained.Strings;
   use type Strings_Pkg.Value_Vector;

   ---------------------------------------------------------------------------
   --  1. Categories (long-lived aliased constants, referenced via _Access)
   ---------------------------------------------------------------------------

   Output_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Output options"),
      Description => To_String_Type ("Settings that control how documentation is produced."));
   Output_Cat         : constant Args.Category_Access := Output_Cat_Storage'Access;

   Lifecycle_Cmds_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Lifecycle commands"),
      Description => To_String_Type ("Serve documents and manage configuration."));
   Lifecycle_Cmds         : constant Args.Category_Access := Lifecycle_Cmds_Storage'Access;

   Content_Cmds_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Content commands"),
      Description => To_String_Type ("Collect and synchronise document sources."));
   Content_Cmds         : constant Args.Category_Access := Content_Cmds_Storage'Access;

   ---------------------------------------------------------------------------
   --  2. Root options / flags — inherited by every subcommand
   ---------------------------------------------------------------------------

   --  Prefix-derived env binding: with Set_Env_Prefix ("DOCGEN") the framework
   --  derives DOCGEN_LOG_LEVEL (upper-case long name, '-' -> '_').  The dump
   --  carries the effective, resolved name (REQ-IRJSON-006).
   Log_Level_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("log-level"),
        Short_Name  => 'l',
        Description => To_String_Type ("Log verbosity for producer operations (error | info | debug)"));

   --  Explicit env binding: Set_Env_Name-style override — the framework reads
   --  DOCPROD_CONFIG, never the derived DOCGEN_CONFIG (FUNC-SHELL-002-A).
   Config_File_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name       => To_String_Type ("config"),
        Short_Name      => 'c',
        Description     => To_String_Type ("Path to an alternate configuration file"),
        Env_Name        => To_String_Type ("DOCPROD_CONFIG"),
        Env_Is_Explicit => True);

   --  Sensitive env binding: the dump records the binding and the sensitive
   --  flag; man pages document the variable NAME, never a value (REQ-MAN-007).
   Token_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("token"),
        Short_Name  => 't',
        Description => To_String_Type ("API authentication token (redacted in diagnostics)"),
        Sensitive   => True);

   --  Default value + per-option category: the dump carries x-aclida-default
   --  and the option-level category reference (REQ-IRJSON-005).
   Profile_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("profile"),
        Short_Name  => 'P',
        Description => To_String_Type ("Documentation profile to render"),
        Category    => Output_Cat,
        Default     => To_String_Type ("default"));

   --  Deprecated with message: help renders a deprecation banner; the dump
   --  carries deprecated + deprecationMessage.
   Use_Legacy_Cache_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name           => To_String_Type ("use-legacy-cache"),
        Description         => To_String_Type ("Render using the pre-1.1 cache layout"),
        Is_Deprecated       => True,
        Deprecation_Message => To_String_Type ("the cache layout is always current since 1.1; drop the flag"));

   --  Hidden flag: accepted on the command line, absent from help AND from
   --  man pages (hidden options are excluded from generation).
   Internal_Census_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("internal-census"),
        Description => To_String_Type ("Reserved for internal usage statistics"),
        Hidden      => True);

   ---------------------------------------------------------------------------
   --  3. `config get|set` — deep nesting (config under root, get/set under config)
   ---------------------------------------------------------------------------

   --  Registered on the `config` PARENT with Inheritable => True (the
   --  factory default): `config get` / `config set` pages show it under
   --  "OPTIONS INHERITED FROM PARENT COMMANDS" (FUNC-MAN-026).
   Config_Store_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("store"),
        Short_Name  => 's',
        Description => To_String_Type ("Configuration store used by get/set"),
        Default     => To_String_Type ("~/.config/docprod/config.toml"));

   Config_Get_Key_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key to read (e.g. render.allow_tokens)"),
        Arity_In    => Args.Required_Single_Arity);

   Config_Set_Key_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key to write"),
        Arity_In    => Args.Required_Single_Arity);

   Config_Set_Value_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("value"),
        Description => To_String_Type ("Configuration value to store"),
        Sensitive   => True,
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  4. `serve` — declared exit codes make this command's EXIT STATUS page
   ---------------------------------------------------------------------------

   Serve_Bind_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("bind"),
        Short_Name  => 'b',
        Description => To_String_Type ("Address the demo document server listens on"),
        Default     => To_String_Type ("127.0.0.1"));

   --  Optional-value option (FUNC-PARSE-029, overload A): "--open" alone
   --  binds the implicit value "system", "--open=firefox" the attached one;
   --  the next word is never consumed.  The dump carries the holder with
   --  "required": false and x-aclida-implicit-value (REQ-IRJSON-018).
   Serve_Open_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Optional_Value_Option
       (Long_Name      => To_String_Type ("open"),
        Description    => To_String_Type ("Open the index in a browser (a bare --open uses the system browser)"),
        Implicit_Value => To_String_Type ("system"));

   --  Display-only default hint (FUNC-HELP-020): the help, the man and the
   --  Markdown pages show "[default: <app name> <version>]"; an absent
   --  --title binds no value.  The dump carries x-aclida-default-hint.
   Serve_Title_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name    => To_String_Type ("title"),
        Description  => To_String_Type ("Title of the served document index"),
        Default_Hint => "<app name> <version>");

   --  Optional positional with a default value and a category: the dump
   --  carries x-aclida-default and x-aclida-category on the positional, and
   --  the pages group it apart from the ungrouped ones (REQ-MAN-014,
   --  REQ-MKDN-010).
   Serve_Docroot_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("docroot"),
        Description => To_String_Type ("Directory the served index is built from"),
        Arity_In    => Args.Optional_Single_Arity,
        Category    => Output_Cat,
        Default     => To_String_Type ("./site"));

   --  Deprecated positional with a message: the pages carry
   --  "(DEPRECATED: <message>)" (man) and "deprecated: <message>" (Markdown).
   Serve_Index_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name                => To_String_Type ("index"),
        Description         => To_String_Type ("File name of the served index"),
        Arity_In            => Args.Optional_Single_Arity,
        Is_Deprecated       => True,
        Deprecation_Message => To_String_Type ("use --title"));

   ---------------------------------------------------------------------------
   --  5. `collect <paths>+` — variadic positional + repeatable option
   ---------------------------------------------------------------------------

   Collect_Paths_Arg : constant Args.Argument_Access :=
     Strings_Pkg.Create_Argument
       (Name        => To_String_Type ("paths"),
        Description => To_String_Type ("Files or directories to gather (one or more)"),
        Arity_In    => Arity.One_Plus);

   Collect_Exclude_Opt : constant Args.Argument_Access :=
     Strings_Pkg.Create_Option
       (Long_Name   => To_String_Type ("exclude"),
        Short_Name  => 'x',
        Description => To_String_Type ("Glob to exclude (may be repeated or listed, e.g. --exclude '*.tmp;*.bak')"),
        Arity_In    => Args.One_Plus,
        Delimiters  => ",;",
        Occurrences => Args.Repeatable,
        Defaults    => Strings_Pkg.Value_Vectors.Empty_Vector & "*.tmp" & "*.bak");

   ---------------------------------------------------------------------------
   --  6. `sync` — command with prerequisites
   ---------------------------------------------------------------------------

   Sync_Dry_Run_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("dry-run"),
        Short_Name  => 'n',
        Description => To_String_Type ("Report the sync plan without transferring anything"));

   ---------------------------------------------------------------------------
   --  7. `sync` standalone environment variables (FUNC-ENV-014): command-scoped
   --     entities whose facets land in the dump and in the ENVIRONMENT section
   --     (REQ-MAN-014, REQ-MKDN-010).
   ---------------------------------------------------------------------------

   --  Required, sensitive, empty value accepted: "(required)",
   --  "[sensitive value]" and "Empty values allowed." on the entry.
   Sync_Token_Env : constant Args.Argument_Access :=
     Strings_Pkg.Create_Environment_Variable
       (Name            => To_String_Type ("DOCPROD_SYNC_TOKEN"),
        Description     => To_String_Type ("Credential presented to the remote registry"),
        Arity_In        => Args.Required_Single_Arity,
        Sensitive       => True,
        Allow_Empty_Env => True);

   --  Categorised with a default: displayed in the "Output options" group
   --  after the uncategorised entries.
   Sync_Region_Env : constant Args.Argument_Access :=
     Strings_Pkg.Create_Environment_Variable
       (Name        => To_String_Type ("DOCPROD_REGION"),
        Description => To_String_Type ("Region of the remote registry"),
        Category    => Output_Cat,
        Default     => To_String_Type ("eu"));

end Doc_Producer_Demo_Args;
