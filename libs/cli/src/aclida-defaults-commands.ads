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
--    * Declare exit-code constants (FUNC-CONF-052)
--    * Provide a Commands_Defaults record for runtime override (FUNC-CONF-003)
--
--  Design Notes:
--    Capacity bounds are the canonical declarations for the command system.
--    Feature packages (Aclida.CLI.Command, Aclida.CLI.Command.Options,
--    Aclida.CLI.Commands.Root_Command) reference them so that SPARK
--    container capacity types match their use site while still exposing a
--    centralised configuration surface.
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
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-050)
--    @relation(FUNC-CONF-051) @relation(FUNC-CONF-052)

with Ada.Command_Line;
with String_Types; use String_Types;

package Aclida.Defaults.Commands
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Command Hierarchy Capacity Bounds  @relation(FUNC-CONF-050)
   ---------------------------------------------------------------------------

   --  Maximum top-level commands in a registry
   Default_Max_Commands : constant Positive := 256;

   --  Maximum aliases per command
   Default_Max_Aliases : constant Positive := 8;

   --  Maximum subcommands per parent command
   Default_Max_Subcommands : constant Positive := 64;

   --  Maximum nested command depth
   Default_Max_Path_Depth : constant Positive := 16;

   --  Maximum aliases per option
   Default_Max_Option_Aliases : constant Positive := 4;

   --  Maximum values stored per option
   Default_Max_Stored_Values : constant Positive := 64;

   --  Maximum extended options per command
   Default_Max_Extended_Options : constant Positive := 64;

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
   Exit_Success : constant Exit_Code := Ada.Command_Line.Success;

   --  General error
   Exit_Failure : constant Exit_Code := Ada.Command_Line.Failure;

   --  Usage / argument error
   Exit_Usage_Error : constant Exit_Code := 2;

   --  Internal / unexpected failure
   Exit_Internal : constant Exit_Code := 3;

   ---------------------------------------------------------------------------
   --  Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Aggregated command defaults for runtime override or generic
   --  instantiation.
   type Commands_Defaults is record
      Max_Commands         : Positive;
      Max_Aliases          : Positive;
      Max_Subcommands      : Positive;
      Max_Path_Depth       : Positive;
      Max_Option_Aliases   : Positive;
      Max_Stored_Values    : Positive;
      Max_Extended_Options : Positive;
   end record;

   --  Default configuration initialised to framework standard values
   Default_Commands_Config : constant Commands_Defaults :=
     (Max_Commands         => Default_Max_Commands,
      Max_Aliases          => Default_Max_Aliases,
      Max_Subcommands      => Default_Max_Subcommands,
      Max_Path_Depth       => Default_Max_Path_Depth,
      Max_Option_Aliases   => Default_Max_Option_Aliases,
      Max_Stored_Values    => Default_Max_Stored_Values,
      Max_Extended_Options => Default_Max_Extended_Options);

end Aclida.Defaults.Commands;
