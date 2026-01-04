-------------------------------------------------------------------------------
--  Options Demo Types - Type Definitions for Options Demo Example
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package defines the custom types and typed option instantiations
--  for the options_demo example, demonstrating:
--    - Constrained integer type with range validation (Port_Number)
--    - Enumeration type with allowed values in help (Output_Format)
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.String_Types; use Aclida.String_Types;

package Options_Demo_Types is

   ---------------------------------------------------------------------------
   --  Custom Types with Constraints
   ---------------------------------------------------------------------------

   --  Port number: 0-65_535 with automatic range validation
   type Port_Number is range 0 .. 65_535;

   --  Output format: enumeration with automatic allowed values in help
   type Output_Format is (Text, Json, Xml);

   ---------------------------------------------------------------------------
   --  Typed Option Package Instantiations
   ---------------------------------------------------------------------------

   --  Integer option package for Port_Number
   package Port_Options is new Aclida.CLI.Types.Constrained.Integers
     (T => Port_Number);

   --  Enumeration option package for Output_Format
   package Format_Options is new Aclida.CLI.Types.Constrained.Enumerations
     (T => Output_Format);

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

   --  Typed enum option with allowed values in help
   --  Help will show: "Output format (text, json, xml)"
   Format_Option : Aclida.CLI.Arguments.Argument_Access :=
     Format_Options.Create_Option
       (Long_Name   => To_String_Type ("format"),
        Short_Name  => 'f',
        Description => To_String_Type ("Output format"),
        Default     => Text);

end Options_Demo_Types;
