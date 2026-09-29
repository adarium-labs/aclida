-------------------------------------------------------------------------------
--  Options Demo Example - Typed Options with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates TYPED OPTIONS with the new API:
--    - Integer option with range validation (port: 0..65_535)
--    - Enum options with configurable CLI/help representations
--    - Automatic type conversion and validation
--    - Default values for typed options
--
--  Usage:
--    options_demo -> Uses defaults (port=8080, format=plain-text)
--    options_demo --port=3000 -> Set port (validated against 0..65_535)
--    options_demo --format=pretty-json -> Set format using trimmed enum name
--    options_demo --format=xml-doc -> Use explicit per-value representation
--    options_demo --profile=safe_mode -> Use underscore separator configuration
--    options_demo --include="*.txt" --include="*.md" -> Repeatable string option
--    options_demo --port=9000 --format=xml-doc --profile=safe_mode -> Multiple options
--    options_demo --help -> Shows configured values in help
--    options_demo --port=99999 -> "Validation failed:" value out of range (exit 2)
--    options_demo --port=0x1F90 -> Radix literal accepted (port=8080)
--    options_demo --port=1 --port=2 -> Usage error: --port given twice (exit 2)
--
--  Key API Features Demonstrated:
--    - Constrained.Integers generic for type-safe integer options
--    - Constrained.Enumerations generic with prefix/suffix trimming,
--      separator selection, and explicit per-value strings
--    - Constrained.Strings generic for repeatable string options
--    - Create_Option with Default parameter
--    - Create_Option with Occurrences => Repeatable (one value per
--      occurrence, each occurrence appends)
--    - Get_Value / Get_Values / Value_Count for type-safe value access in handlers
--    - Automatic range/enum validation
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Options_Demo_Types;
with Options_Demo_Handler;

procedure Options_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Types renames Options_Demo_Types;
   package Handler renames Options_Demo_Handler;

   use String_Types;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("options_demo"),
        Description => To_String_Type ("Demonstrates typed options and enum representations"),
        Handler     => Handler.Handle_Options'Access);

   Exit_Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Root.Add_Option (App, Types.Port_Option);
   Root.Add_Option (App, Types.Format_Option);
   Root.Add_Option (App, Types.Profile_Option);
   Root.Add_Option (App, Types.Include_Option);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Options_Demo;
