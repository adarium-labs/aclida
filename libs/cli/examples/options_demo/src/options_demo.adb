-------------------------------------------------------------------------------
--  Options Demo Example - Typed Options with Aclida CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates TYPED OPTIONS with the new API:
--    - Integer option with range validation (port: 0..65_535)
--    - Enum option showing allowed values in help (format: text|json|xml)
--    - Automatic type conversion and validation
--    - Default values for typed options
--
--  Usage:
--    options_demo                     -> Uses defaults (port=8080, format=text)
--    options_demo --port=3000         -> Set port (validated against 0..65_535)
--    options_demo --format=json       -> Set format (validated against enum)
--    options_demo --port=9000 --format=xml -> Multiple options
--    options_demo --help              -> Shows type info in help
--    options_demo --port=99999        -> Error: value out of range
--
--  POSIX Short Option Syntax (per Utility Conventions):
--    options_demo -p1234              -> Attached value (no space)
--    options_demo -fjson              -> Attached value (letters)
--    options_demo -p 5678             -> Space-separated value
--    options_demo -p3000 -fxml        -> Multiple options with attached values
--
--  Key API Features Demonstrated:
--    - Constrained.Integers generic for type-safe integer options
--    - Constrained.Enumerations generic for type-safe enum options
--    - Create_Option with Default parameter
--    - Get_Value for type-safe value access in handlers
--    - Automatic range/enum validation
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Commands.Root_Command;
with Options_Demo_Types;
with Options_Demo_Handler;

procedure Options_Demo is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Types renames Options_Demo_Types;
   package Handler renames Options_Demo_Handler;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("options_demo"),
        Description =>
          To_String_Type ("Demonstrates typed options with validation"),
        Handler     => Handler.Handle_Options'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Typed Options
   --
   --  The typed options are defined in Options_Demo_Types:
   --    - Port_Option: Integer option with range 0..65_535, default 8080
   --    - Format_Option: Enum option with values text|json|xml, default text
   ---------------------------------------------------------------------------
   Root.Add_Option (App, Types.Port_Option);
   Root.Add_Option (App, Types.Format_Option);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Options_Demo;
