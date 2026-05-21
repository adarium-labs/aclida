--------------------------------------------------------------------------------
--  Aclida.Defaults.Commands - Command Hierarchy Defaults and Exit Codes
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Defaults.Commands
--
--  Purpose:
--    Centralise command-hierarchy capacity bounds, built-in flag string
--    constants, and exit-code constants.  Provides a single reference point
--    for all command-tree configuration limits and well-known strings.
--
--  Responsibilities:
--    * Declare command hierarchy capacity constants (FUNC-CONF-050)
--    * Declare built-in help/version flag name and description strings
--      (FUNC-CONF-051)
--    * Re-export exit-code constants from Root_Command (FUNC-CONF-052)
--
--  Design Notes:
--    Capacity bounds are aliases of the canonical declarations in
--    Aclida.CLI.Command and Aclida.CLI.Command.Options.  The Defaults
--    package provides a convenient single reference point; canonical
--    declarations stay in their original packages because SPARK container
--    capacity types must match their use site.
--
--    Exit-code constants are semantically equivalent to those in
--    Aclida.CLI.Commands.Root_Command.  The Defaults.Commands versions
--    are preferred for application code that wants a single with point
--    for all command-level configuration.
--
--    String_Type constants are exposed as expression functions because
--    String_Type is a private type whose internal representation may not
--    be SPARK-visible for direct constant initialization.
--
--  External Effects: None (pure constant definitions only)
--  Thread Safety: Not applicable (constant definitions only)
--  SPARK Status: SPARK_Mode => On
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-050) @relation(FUNC-CONF-051)
--    @relation(FUNC-CONF-052)

with Ada.Command_Line;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Commands.Root_Command;
with String_Types; use String_Types;

package Aclida.Defaults.Commands
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Command Hierarchy Capacity Bounds  @relation(FUNC-CONF-050)
   ---------------------------------------------------------------------------

   --  Maximum top-level commands in a registry
   --  (canonical: Aclida.CLI.Command.Max_Commands)
   Default_Max_Commands : constant Positive := Aclida.CLI.Command.Max_Commands;

   --  Maximum aliases per command
   --  (canonical: Aclida.CLI.Command.Max_Aliases)
   Default_Max_Aliases : constant Positive := Aclida.CLI.Command.Max_Aliases;

   --  Maximum subcommands per parent command
   --  (canonical: Aclida.CLI.Command.Max_Subcommands)
   Default_Max_Subcommands : constant Positive := Aclida.CLI.Command.Max_Subcommands;

   --  Maximum nested command depth
   --  (canonical: Aclida.CLI.Command.Max_Path_Depth)
   Default_Max_Path_Depth : constant Positive := Aclida.CLI.Command.Max_Path_Depth;

   --  Maximum aliases per option
   --  (canonical: Aclida.CLI.Command.Options.Max_Option_Aliases)
   Default_Max_Option_Aliases : constant Positive := Aclida.CLI.Command.Options.Max_Option_Aliases;

   --  Maximum values stored per option
   --  (canonical: Aclida.CLI.Command.Options.Max_Stored_Values)
   Default_Max_Stored_Values : constant Positive := Aclida.CLI.Command.Options.Max_Stored_Values;

   --  Maximum extended options per command
   --  (canonical: Aclida.CLI.Command.Options.Max_Extended_Options)
   Default_Max_Extended_Options : constant Positive := Aclida.CLI.Command.Options.Max_Extended_Options;

   ---------------------------------------------------------------------------
   --  Built-In Flag Names and Descriptions  @relation(FUNC-CONF-051)
   ---------------------------------------------------------------------------

   --  Built-in --help flag long name
   function Builtin_Help_Long return String_Type
   is (To_String_Type ("help"));

   --  Built-in --help flag description
   function Builtin_Help_Description return String_Type
   is (To_String_Type ("Display this help message and exit"));

   --  Built-in --version flag long name
   function Builtin_Version_Long return String_Type
   is (To_String_Type ("version"));

   --  Built-in --version flag description
   function Builtin_Version_Description return String_Type
   is (To_String_Type ("Display version information and exit"));

   ---------------------------------------------------------------------------
   --  Exit Code Constants  @relation(FUNC-CONF-052)
   ---------------------------------------------------------------------------

   --  Exit code type mirroring Ada.Command_Line.Exit_Status.
   --  Use these constants instead of raw integer literals for readability.
   subtype Exit_Code is Ada.Command_Line.Exit_Status;

   --  Normal termination
   --  (canonical: Aclida.CLI.Commands.Root_Command.Exit_Success)
   Exit_Success : constant Exit_Code := Aclida.CLI.Commands.Root_Command.Exit_Success;

   --  General error
   --  (canonical: Aclida.CLI.Commands.Root_Command.Exit_Failure)
   Exit_Failure : constant Exit_Code := Aclida.CLI.Commands.Root_Command.Exit_Failure;

   --  Usage / argument error
   --  (canonical: Aclida.CLI.Commands.Root_Command.Exit_Usage_Error)
   Exit_Usage_Error : constant Exit_Code := Aclida.CLI.Commands.Root_Command.Exit_Usage_Error;

   --  Internal / unexpected failure
   --  (canonical: Aclida.CLI.Commands.Root_Command.Exit_Internal)
   Exit_Internal : constant Exit_Code := Aclida.CLI.Commands.Root_Command.Exit_Internal;

end Aclida.Defaults.Commands;
