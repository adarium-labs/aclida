-------------------------------------------------------------------------------
--  Validation App Example - Typed Arguments with Custom Validators
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates TYPED VALIDATION with the new API:
--    - Constrained.Integers for age (0..150) and port (1..65_535)
--    - Constrained.Enumerations for role (user, admin, guest)
--    - Custom validators beyond range checking
--    - Validation error output with suggestions
--
--  Usage:
--    validation_app --age=25                    -> Valid age
--    validation_app --age=200                   -> ERROR: out of range
--    validation_app --age=15                    -> WARNING: under 18
--    validation_app --port=80                   -> WARNING: privileged port
--    validation_app --port=8080 --role=admin    -> Valid configuration
--    validation_app --help                      -> Shows type info
--
--  Key API Features Demonstrated:
--    - Constrained.Integers with range validation
--    - Constrained.Enumerations with allowed values
--    - Custom Validation_Result for additional checks
--    - Integration with Root_Command pattern
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Commands.Root_Command;
with Validation_App_Types;
with Validation_App_Handler;

procedure Validation_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Types renames Validation_App_Types;
   package Handler renames Validation_App_Handler;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("validation_app"),
        Description => To_String_Type ("Demonstrates typed validation"),
        Handler     => Handler.Handle_Registration'Access);

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Register Custom Validators
   ---------------------------------------------------------------------------
   Types.Register_Validators;

   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Typed Options
   --
   --  These options demonstrate different validation patterns:
   --    - Age_Option: Integer 0..150, with custom adult validator
   --    - Port_Option: Integer 1..65_535, with custom privileged port check
   --    - Role_Option: Enum user|admin|guest with default
   --    - Old_Verbose_Flag: Deprecated flag (demonstrates deprecation display)
   ---------------------------------------------------------------------------
   Root.Add_Option (App, Types.Age_Option);
   Root.Add_Option (App, Types.Port_Option);
   Root.Add_Option (App, Types.Role_Option);
   Root.Add_Flag (App, Types.Old_Verbose_Flag);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Validation_App;
