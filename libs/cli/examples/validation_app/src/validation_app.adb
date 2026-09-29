-------------------------------------------------------------------------------
--  Validation App Example - Typed Arguments with Custom Validators
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates TYPED VALIDATION with the new API:
--    - Constrained.Integers for age (0..150) and port (1..65_535)
--    - Constrained.Enumerations for role with trimmed and explicit CLI values
--    - Custom validators beyond range checking
--    - Validation error output with user-facing enum representations
--
--  Every check below is made by the framework before the handler runs; a
--  failure is a usage error (exit 2).
--
--  Usage:
--    validation_app --age=25 -> Valid age
--    validation_app --age=0x19 -> Valid age (radix literal, 25)
--    validation_app --age=200 -> ERROR: out of range (exit 2)
--    validation_app --age=15 -> ERROR: must be at least 18 (exit 2)
--    validation_app --age=25 --port=80 -> ERROR: privileged port (exit 2)
--    validation_app --age=25 --port=8080 --role=admin-user -> Valid configuration
--    validation_app --port=8080 --role=admin-user -> ERROR: --age is required (exit 2)
--    validation_app --help -> Shows configured enum values in help
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Commands.Root_Command;
with Validation_App_Types;
with Validation_App_Handler;

procedure Validation_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Types renames Validation_App_Types;
   package Handler renames Validation_App_Handler;

   use String_Types;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("validation_app"),
        Description => To_String_Type ("Demonstrates typed validation and enum representations"),
        Handler     => Handler.Handle_Registration'Access);

   Exit_Status : Root.Exit_Code;

begin
   Types.Register_Validators;

   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   Root.Add_Option (App, Types.Age_Option);
   Root.Add_Option (App, Types.Port_Option);
   Root.Add_Option (App, Types.Role_Option);
   Root.Add_Flag (App, Types.Old_Verbose_Flag);

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Validation_App;
