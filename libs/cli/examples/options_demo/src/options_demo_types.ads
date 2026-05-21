-------------------------------------------------------------------------------
--  Options Demo Types - Type Definitions for Options Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package defines the custom types and typed option instantiations
--  for the options_demo example, demonstrating:
--    - Constrained integer type with range validation (Port_Number)
--    - Enumeration type with configurable user-facing representations
--      (Output_Format, Output_Profile)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Options_Demo_Types is

    pragma Elaborate_Body;

    package Args renames Aclida.CLI.Arguments;
    package Ari renames Aclida.CLI.Arity;
    package Strings is new Aclida.CLI.Types.Constrained.Strings;

    ---------------------------------------------------------------------------
    --  Custom Types with Constraints
    ---------------------------------------------------------------------------

   --  Port number: 0-65_535 with automatic range validation
   type Port_Number is range 0 .. 65_535;

   --  Output format: enum names trimmed for CLI/help, with one explicit mapping.
   type Output_Format is (Format_Plain_Text_Enum, Format_Json_Enum, Format_Xml_Enum, Format_Pretty_Json_Enum);

   --  Output profile: enum names trimmed and rendered with underscore separator.
   type Output_Profile is (Profile_Fast_Mode_Enum, Profile_Safe_Mode_Enum);

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   --  Integer option package for Port_Number
   package Port_Options is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);

   --  Enumeration option package for Output_Format
   package Format_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Format);

   --  Enumeration option package for Output_Profile
   package Profile_Options is new Aclida.CLI.Types.Constrained.Enumerations (T => Output_Profile);

   ---------------------------------------------------------------------------
   --  Option Definitions (shared between main and handler)
   ---------------------------------------------------------------------------

   --  Typed integer option with range validation
   --  Help will show: "Port number (0 .. 65_535)"
   Port_Option : Aclida.CLI.Arguments.Argument_Access :=
     Port_Options.Create_Option
       (Long_Name   => To_String_Type ("port"),
        Short_Name  => 'p',
        Description => To_String_Type ("Server port number"),
        Default     => 8080);

   --  Typed enum option with configurable values in help
   --  Help will show: "Output format (plain-text, json, xml-doc, pretty-json)"
   Format_Option : Aclida.CLI.Arguments.Argument_Access :=
     Format_Options.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Output format"),
        Default     => Format_Plain_Text_Enum);

    --  Typed enum option rendered with underscore-separated values.
    --  Help will show: "Output profile (fast_mode, safe_mode)"
    Profile_Option : Aclida.CLI.Arguments.Argument_Access :=
      Profile_Options.Create_Option
        (Long_Name   => To_String_Type ("profile"),
         Short_Name  => 'r',
         Description => To_String_Type ("Output profile naming style"),
         Default     => Profile_Fast_Mode_Enum);

    --  Variadic string option: accepts multiple file patterns.
    --  Uses Ari.Any_Count (0..infinity) so the option is optional but,
    --  when provided, can be specified multiple times.
    --  Help left column will show: --include <INCLUDE...>
    Include_Option : Args.Argument_Access :=
      Strings.Create_Option
        (Long_Name   => To_String_Type ("include"),
         Short_Name  => 'i',
         Description => To_String_Type ("File patterns to include (can be repeated)"),
         Arity_In    => Ari.Any_Count);

 end Options_Demo_Types;
