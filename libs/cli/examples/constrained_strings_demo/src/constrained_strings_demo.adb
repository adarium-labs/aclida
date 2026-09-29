-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Main Procedure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates the full Aclida.CLI.Types.Constrained.Strings API:
--
--    FUNC-CS-001  Package instantiation (Strings package in demo_types)
--    FUNC-CS-002  Derived String_Argument and String_Option types
--    FUNC-CS-003  Create_Argument / Create_Option with captured handles
--    FUNC-CS-004  Has_Value / Get_Value through captured handles in handlers
--    FUNC-CS-005  Built-in string constraints (length, chars, prefix, suffix,
--                 substring, allowed values)
--    FUNC-CS-006  No built-in regex; custom validator used instead
--    FUNC-CS-007  Add_Validator (instance) + Set_Type_Validator (type-level)
--    FUNC-CS-008  Constraint_Builder (.Equals, .Starts_With, .Length_In_Range)
--    FUNC-CS-009  When_Value_Requires, When_Starts_With_Forbids,
--                 When_Length_In_Range_Requires, registered with
--                 Add_Constraint (enforced before the handler runs)
--    FUNC-CS-010  All runtime ops via captured handles — no context lookup
--
--  Command Structure:
--    constrained_strings_demo
--      register <username> --email=<e> [--format=json|yaml|text]
--      tag <name> [--output=<path>]
--
--  Usage:
--    constrained_strings_demo --help
--    constrained_strings_demo register ada --email=ada@example.com
--    constrained_strings_demo register ada --email=ada@example.com --format=json
--    constrained_strings_demo register x  --email=ada@example.com  # length error
--    constrained_strings_demo register ada --email=invalid          # email error
--    constrained_strings_demo register ada --email=a@b.c --format=other  # allowed-values error
--    constrained_strings_demo tag svc-backend --output=/tmp/run.log
--    constrained_strings_demo tag no_prefix    # prefix error
--    constrained_strings_demo tag svc-db --output=/tmp/run.txt  # suffix error
--

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Constrained_Strings_Demo_Types;
with Constrained_Strings_Demo_Handler;
with Constrained_Strings_Demo_Constraints;

procedure Constrained_Strings_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Types renames Constrained_Strings_Demo_Types;
   package Handler renames Constrained_Strings_Demo_Handler;
   package Rules renames Constrained_Strings_Demo_Constraints;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Root Command
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("constrained_strings_demo"),
        Description => To_String_Type ("Demonstrates Aclida.CLI.Types.Constrained.Strings API"));

   ---------------------------------------------------------------------------
   --  Subcommand Definitions
   ---------------------------------------------------------------------------

   Register_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name        => To_String_Type ("register"),
        Description => To_String_Type ("Register a new account (shows length/char/allowed-value/email validation)"));

   Tag_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (Name        => To_String_Type ("tag"),
        Description => To_String_Type ("Apply a service tag (shows prefix/suffix/substring validation)"));

   Register_Id : Cmd.Command_Id;
   Tag_Id      : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Register built-in constraints and validators on each handle
   --  (must happen before adding arguments to the command tree so that the
   --  framework sees the constraints when generating help text)
   ---------------------------------------------------------------------------
   Types.Register_All;

   ---------------------------------------------------------------------------
   --  Application metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("0.1.0-dev"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register subcommands and capture their IDs for per-command options
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Register_Cmd, Register_Id, Handler.Handle_Register'Access);
   Root.Add_Subcommand (App, Tag_Cmd, Tag_Id, Handler.Handle_Tag'Access);

   ---------------------------------------------------------------------------
   --  "register" arguments and options
   --
   --  Username_Arg  : positional — length 3..32, alphanumeric + '-'
   --  Email_Option  : --email/-e — custom email-pattern validator
   --  Format_Option : --format/-f — allowed: json, yaml, text (default: text)
   ---------------------------------------------------------------------------
   Root.Add_Argument (App, Register_Id, Types.Username_Arg);
   Root.Add_Option (App, Register_Id, Types.Email_Option);
   Root.Add_Option (App, Register_Id, Types.Format_Option);

   ---------------------------------------------------------------------------
   --  "tag" arguments and options
   --
   --  Tag_Name_Arg  : positional — must start with "svc-"
   --  Output_Option : --output/-o — must end with ".log", must contain "/"
   ---------------------------------------------------------------------------
   Root.Add_Argument (App, Tag_Id, Types.Tag_Name_Arg);
   Root.Add_Option (App, Tag_Id, Types.Output_Option);

   ---------------------------------------------------------------------------
   --  Relationship rules (FUNC-CS-009), enforced before the handler runs
   --
   --  register --format=json          requires --email
   --  register <3..5-char username>   requires --email
   --  tag svc-tmp-*                   forbids  --output
   ---------------------------------------------------------------------------
   Root.Add_Constraint (App, Rules.Json_Format_Requires_Email);
   Root.Add_Constraint (App, Rules.Short_Username_Requires_Email);
   Root.Add_Constraint (App, Rules.Tmp_Tag_Forbids_Output);

   ---------------------------------------------------------------------------
   --  Run
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Constrained_Strings_Demo;
