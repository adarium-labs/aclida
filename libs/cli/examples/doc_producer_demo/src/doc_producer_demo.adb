-------------------------------------------------------------------------------
--  Doc Producer Demo — Producer Vehicle for Doc Renderers (MAN-PAGE-GEN)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  doc_producer_demo is the REQ-MAN-006 producer vehicle: a normal Aclida
--  application whose registry is doc-rich on purpose.  Its hidden built-in
--  `__dump-registry` subcommand (REQ-IRJSON-008) exports the Command IR JSON
--  dump, and the external `aclida-doc` tool (MAN-PAGE-GEN, ADR-0024) renders
--  one man(7) page per non-hidden command from that document:
--
--     doc_producer_demo __dump-registry | aclida-doc --output-dir man/
--
--  Facet checklist (which registration lands which dump facet):
--
--    Set_Authors (2 authors)      info.x-aclida-authors -> AUTHORS + .TH
--    Set_Version                  info.version          -> .TH source
--    description/longDescription  NAME + DESCRIPTION sections
--    Set_Env_Prefix ("DOCGEN")    prefix-derived env names (REQ-IRJSON-006)
--    explicit / sensitive env     explicit + sensitive shapes (REQ-MAN-007)
--    Default on options           x-aclida-default
--    deprecated flag + message    deprecated + deprecationMessage
--    hidden flag / command        hidden (excluded from man generation)
--    categories (cmd + option)    x-aclida-categories (REQ-IRJSON-005)
--    Add_Exit_Code                exitCodes -> EXIT STATUS (REQ-IRJSON-004)
--    Make_Topic                   parsingMode "topic" (pinned topic pages)
--    parent config options        inherited-options subsection (FUNC-MAN-026)
--    variadic arities             arguments[] shapes
--    Add_Prerequisite             x-aclida-prerequisites (REQ-IRJSON-007)
--    Register_Value_Provider      info.x-aclida-value-providers -> the value
--                                 precedence paragraph (REQ-MAN-015)
--    Add_Constraint (Co_Occurring) x-aclida-constraints -> CONSTRAINTS (REQ-MAN-012)
--    Add_Constraint (serve, At_Least_One) command-scoped constraint (FUNC-VAL-017)
--    Add_Environment_Variable     required / sensitive / allow-empty / categorised
--                                 / default standalone entries (REQ-MAN-014)
--    positionals                  default + category, deprecated with message,
--                                 sensitive (REQ-MAN-014)
--    multi-value default          x-aclida-default array (collect --exclude)
--
--  Every facet lands via public, implemented libs/cli APIs only.
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Prerequisites;
with Aclida.CLI.Validation.Typed_Relationships;

with String_Types; use String_Types;

with Doc_Producer_Demo_Args;
with Doc_Producer_Demo_Handlers;
with Doc_Producer_Demo_Provider;

procedure Doc_Producer_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Prereqs renames Aclida.CLI.Prerequisites;
   package TR renames Aclida.CLI.Validation.Typed_Relationships;
   package A renames Doc_Producer_Demo_Args;
   package H renames Doc_Producer_Demo_Handlers;

   ---------------------------------------------------------------------------
   --  Root command (Normal mode by default)
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("doc_producer_demo"),
        Description => To_String_Type ("Documentation producer reference app (feeds aclida-doc)"),
        Handler     => H.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommand value objects — mutated BEFORE Add_Subcommand (registration
   --  takes a copy): long descriptions, prerequisites, hidden state.
   ---------------------------------------------------------------------------

   Config_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("config"), Description => To_String_Type ("Read or update the producer configuration"));

   Config_Get_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("get"), Description => To_String_Type ("Print a configuration value"));

   Config_Set_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("set"), Description => To_String_Type ("Update a configuration value"));

   Serve_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("serve"), Description => To_String_Type ("Run the demo document server"));

   Collect_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name => To_String_Type ("collect"), Description => To_String_Type ("Gather document sources for rendering"));

   Sync_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name        => To_String_Type ("sync"),
        Description => To_String_Type ("Synchronise document sources with the remote registry"));

   --  Hidden command — accepted at runtime, visible NOWHERE in help or in the
   --  man pages rendered from the dump (FUNC-MAN-004 exclusion case).
   Introspect_Cmd : Cmd.Command :=
     Cmd.Make_Command (Name => To_String_Type ("_introspect"), Description => To_String_Type ("Internal diagnostics"));

   --  Help-only topic (HELP-TOPICS / REQ-TOPIC-001..004): registered like a
   --  subcommand with no handler; dispatching prints the Long_Description and
   --  the dump marks it parsingMode "topic".
   Pipeline_Topic : Cmd.Command :=
     Cmd.Make_Topic
       (Name             => To_String_Type ("pipeline"),
        Description      => To_String_Type ("How this app feeds the doc renderers"),
        Long_Description =>
          To_String_Type
            ("PIPELINE - how doc_producer_demo feeds the doc renderers"
             & ASCII.LF
             & ASCII.LF
             & "doc_producer_demo is a documentation producer: its registry exists"
             & ASCII.LF
             & "to be exported, not read.  Run"
             & ASCII.LF
             & ASCII.LF
             & "  doc_producer_demo __dump-registry | aclida-doc --output-dir man/"
             & ASCII.LF
             & ASCII.LF
             & "to render one man(7) page per command.  The ROFF layer must survive"
             & ASCII.LF
             & "these producer-string shapes (escaping golden coverage):"
             & ASCII.LF
             & "- a line that starts with a hyphen"
             & ASCII.LF
             & ".a line that starts with a period"
             & ASCII.LF
             & "'a line that starts with a single quote"
             & ASCII.LF
             & "backslashes such as \mnt\share and a Windows path C:\Users\demo"
             & ASCII.LF
             & "matched quotes: ""aclida-doc"" plus one stray 'quote'."
             & ASCII.LF
             & ASCII.LF
             & "Render contract: docs/requirements/man-pages.sdoc (MAN-PAGE-GEN)."));

   Config_Id     : Cmd.Command_Id;
   Config_Get_Id : Cmd.Command_Id;
   Config_Set_Id : Cmd.Command_Id;
   Serve_Id      : Cmd.Command_Id;
   Collect_Id    : Cmd.Command_Id;
   Sync_Id       : Cmd.Command_Id;
   Introspect_Id : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  1. Application identity — description, long description, version,
   --     AUTHORS (info.x-aclida-authors), env prefix.
   ---------------------------------------------------------------------------

   Root.Set_Version (App, To_String_Type ("0.1.0"));

   --  Two authors, registration order — rendered verbatim by the man AUTHORS
   --  section and used for .TH source attribution (REQ-IRJSON-011/FUNC-MAN-020).
   Root.Set_Authors (App, [To_String_Type ("Demo Maintainers"), To_String_Type ("Demo Contributors")]);

   Root.Set_Long_Description
     (App,
      To_String_Type
        ("doc_producer_demo is a documentation producer: its command registry"
         & ASCII.LF
         & "exists to be exported, not executed.  Dump it with __dump-registry"
         & ASCII.LF
         & "and pipe the document into the external aclida-doc renderer to"
         & ASCII.LF
         & "obtain one man(7) page per command."));

   Root.Set_Epilogue
     (App,
      To_String_Type
        ("Examples:"
         & ASCII.LF
         & "  doc_producer_demo __dump-registry | aclida-doc --output-dir man/"
         & ASCII.LF
         & "  doc_producer_demo config get render.allow_tokens"
         & ASCII.LF
         & "  doc_producer_demo collect ./out ./man --exclude *.tmp"
         & ASCII.LF
         & ASCII.LF
         & "Docs: https://aclida.dev/guide/how-to/man-pages"));

   --  Application-level env prefix — options without an explicit env name are
   --  auto-bound to DOCGEN_<UPPER_LONG_NAME> (help, dump, and runtime share
   --  one Resolve_Effective_Name, REQ-ENVPREF-002).
   Root.Set_Env_Prefix (App, To_String_Type ("DOCGEN"));

   --  Render the "Environment variables:" section in help (FUNC-HELP-010).
   Root.Set_Env_Section_In_Help (App, True);

   ---------------------------------------------------------------------------
   --  2. Root options — one handle per env/default/deprecated/hidden/category
   --     shape.  All are Inheritable (the default), so every subcommand page
   --     rendered from the dump shows an inherited-options subsection.
   ---------------------------------------------------------------------------

   Root.Add_Option (App, A.Log_Level_Opt);          --  prefix-derived DOCGEN_LOG_LEVEL
   Root.Add_Option (App, A.Config_File_Opt);        --  explicit DOCPROD_CONFIG
   Root.Add_Option (App, A.Token_Opt);              --  sensitive DOCGEN_TOKEN
   Root.Add_Option (App, A.Profile_Opt);            --  default value + option category
   Root.Add_Flag (App, A.Use_Legacy_Cache_Flag);    --  deprecated with message
   Root.Add_Flag (App, A.Internal_Census_Flag);     --  hidden

   ---------------------------------------------------------------------------
   --  3. Command-value-only metadata — BEFORE registration (registration
   --     takes a copy).
   ---------------------------------------------------------------------------

   --  `serve` long description: the man DESCRIPTION body favours long text
   --  (FUNC-MAN-007).
   Cmd.Set_Long_Description
     (Serve_Cmd,
      To_String_Type
        ("Start a long-lived demo server that hands the rendered documents to"
         & ASCII.LF
         & "callers.  The server binds to --bind and exits non-zero when the"
         & ASCII.LF
         & "document store is unavailable (see EXIT STATUS)."));

   --  `sync` prerequisites: declared on the Command VALUE before Add_Subcommand
   --  (x-aclida-prerequisites, REQ-IRJSON-007).
   Cmd.Add_Prerequisite
     (Sync_Cmd,
      Prereqs.Require_Directory
        (Path    => To_String_Type ("/var/tmp/docprod"),
         Message => To_String_Type ("the document staging directory must exist before syncing")));

   Cmd.Add_Prerequisite
     (Sync_Cmd,
      Prereqs.Require_Environment
        (Variable_Name => To_String_Type ("DOCPROD_SYNC_TOKEN"),
         Message       => To_String_Type ("DOCPROD_SYNC_TOKEN must be set to authenticate the remote registry")));

   --  Hidden state before registration.
   Cmd.Set_Hidden (Introspect_Cmd, True);

   ---------------------------------------------------------------------------
   --  4. Subcommands — nested `config get`/`config set` gives a 3-level tree
   --     (deep filename derivation: doc_producer_demo-config-get.1).
   ---------------------------------------------------------------------------

   Root.Add_Subcommand (App, Config_Cmd, Config_Id, null);
   Root.Add_Subcommand (App, Config_Id, Config_Get_Cmd, Config_Get_Id, H.Handle_Config_Get'Access);
   Root.Add_Subcommand (App, Config_Id, Config_Set_Cmd, Config_Set_Id, H.Handle_Config_Set'Access);

   --  Parent-scope option on `config`: Inheritable (default) so both children
   --  render it under "OPTIONS INHERITED FROM PARENT COMMANDS" (FUNC-MAN-026).
   Root.Add_Option (App, Config_Id, A.Config_Store_Opt);
   Root.Add_Argument (App, Config_Get_Id, A.Config_Get_Key_Arg);
   Root.Add_Argument (App, Config_Set_Id, A.Config_Set_Key_Arg);
   Root.Add_Argument (App, Config_Set_Id, A.Config_Set_Value_Arg);

   Root.Add_Subcommand (App, Serve_Cmd, Serve_Id, H.Handle_Serve'Access);
   Root.Add_Option (App, Serve_Id, A.Serve_Bind_Opt);
   Root.Add_Option (App, Serve_Id, A.Serve_Open_Opt);
   Root.Add_Option (App, Serve_Id, A.Serve_Title_Opt);
   Root.Add_Argument (App, Serve_Id, A.Serve_Docroot_Arg);   --  default + category (positional)
   Root.Add_Argument (App, Serve_Id, A.Serve_Index_Arg);     --  deprecated with message (positional)

   Root.Add_Subcommand (App, Collect_Cmd, Collect_Id, H.Handle_Collect'Access);
   Root.Add_Argument (App, Collect_Id, A.Collect_Paths_Arg);
   Root.Add_Option (App, Collect_Id, A.Collect_Exclude_Opt);

   Root.Add_Subcommand (App, Sync_Cmd, Sync_Id, H.Handle_Sync'Access);
   Root.Add_Flag (App, Sync_Id, A.Sync_Dry_Run_Flag);
   Root.Add_Environment_Variable (App, Sync_Id, A.Sync_Token_Env);    --  required + sensitive + allow-empty
   Root.Add_Environment_Variable (App, Sync_Id, A.Sync_Region_Env);   --  categorised, default

   --  Hidden command (registered with a handler like any other command).
   Root.Add_Subcommand (App, Introspect_Cmd, Introspect_Id, H.Handle_Introspect'Access);

   ---------------------------------------------------------------------------
   --  5. Command categories (x-aclida-categories, REQ-IRJSON-005).
   ---------------------------------------------------------------------------

   Root.Set_Category (App, Config_Id, A.Lifecycle_Cmds);
   Root.Set_Category (App, Serve_Id, A.Lifecycle_Cmds);
   Root.Set_Category (App, Collect_Id, A.Content_Cmds);
   Root.Set_Category (App, Sync_Id, A.Content_Cmds);

   ---------------------------------------------------------------------------
   --  6. Help topic — parameterless registration overload (REQ-TOPIC-003).
   ---------------------------------------------------------------------------

   Root.Add_Subcommand (App, Pipeline_Topic);

   ---------------------------------------------------------------------------
   --  7. Declared exit codes (EXIT-CODE-DECLARATION; dump facet exitCodes,
   --     REQ-IRJSON-004; man EXIT STATUS, FUNC-MAN-018).  Declared AFTER every
   --     Add_Subcommand so each Id resolves in the registry.
   ---------------------------------------------------------------------------

   Root.Add_Exit_Code (App, 0, To_String_Type ("Success"));
   Root.Add_Exit_Code (App, 2, To_String_Type ("Usage error"));

   Root.Add_Exit_Code (App, Serve_Id, 0, To_String_Type ("Success"));
   Root.Add_Exit_Code (App, Serve_Id, 69, To_String_Type ("Document store unavailable (EX_UNAVAILABLE)"));
   Root.Add_Exit_Code (App, Serve_Id, 74, To_String_Type ("I/O error while writing documents (EX_IOERR)"));

   Root.Add_Exit_Code (App, Config_Get_Id, 0, To_String_Type ("Success"));
   Root.Add_Exit_Code (App, Config_Get_Id, 2, To_String_Type ("Usage error"));
   Root.Add_Exit_Code (App, Config_Get_Id, 67, To_String_Type ("Key not found (EX_NOTFOUND)"));

   pragma Unreferenced (Introspect_Id);

   ---------------------------------------------------------------------------
   --  8. Value provider (info.x-aclida-value-providers, REQ-MAN-015): a
   --     site-wide source with no entry yet — the documentation states the
   --     value precedence when a provider is registered.
   ---------------------------------------------------------------------------

   Root.Register_Value_Provider (App, Doc_Producer_Demo_Provider.Instance_Ref);

   ---------------------------------------------------------------------------
   --  9. Constraint (x-aclida-constraints, REQ-MAN-012): the configuration
   --     file and the profile only make sense together.  Both absent (the
   --     case of every command line of the sample session) satisfies it.
   ---------------------------------------------------------------------------

   Root.Add_Constraint (App, TR.Co_Occurring ([A.Config_File_Opt, A.Profile_Opt]));

   --  A command-scoped constraint (FUNC-VAL-017, ADR-0034): `serve` must be
   --  told how the index is reached, an explicit --bind address (its default
   --  does not count) or --open.  Declared on `serve`, it leaves every other
   --  command alone, and only the serve pages document it.
   Root.Add_Constraint (App, Serve_Id, TR.At_Least_One ([A.Serve_Bind_Opt, A.Serve_Open_Opt]));

   ---------------------------------------------------------------------------
   --  10. Run — dispatches help / version / completion / __dump-registry
   --      / handler (the dump seam early-bypasses the normal dispatch).
   ---------------------------------------------------------------------------

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Doc_Producer_Demo;
