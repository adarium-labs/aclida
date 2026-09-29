-------------------------------------------------------------------------------
--  Validation App Handler - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Reads all typed option values through the captured handles declared in
--  Validation_App_Types. No Ctx.Get_Option_Or or Ctx.Get_Flag calls are
--  made here (FUNC-HCAA-002, FUNC-ECN-004).
--
-------------------------------------------------------------------------------

with Ada.Strings.Fixed; use Ada.Strings.Fixed;
with Ada.Text_IO;
with String_Types;      use String_Types;
with Validation_App_Types;

package body Validation_App_Handler is

   package IO renames Ada.Text_IO;
   package Types renames Validation_App_Types;

   --  The handler runs only after the framework has converted every value
   --  (radix literals included), checked the ranges, run the custom
   --  validators and checked that the required --age is present; any
   --  failure is a usage error (exit 2) reported under "Validation failed:".
   --  So it only reads the typed values (defaults apply to --port / --role).
   procedure Handle_Registration (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);

      Age_Value  : constant Types.Age_Type := Types.Age_Options.Get_Value (Types.Age_Option);
      Port_Value : constant Types.Port_Number := Types.Port_Options.Get_Value (Types.Port_Option);
      Role_Value : constant Types.User_Role := Types.Role_Options.Get_Value (Types.Role_Option);
      Role_Str   : constant String := To_Latin_1 (Types.Role_Options.Representation_Of (Role_Value));
   begin
      IO.Put_Line ("All validations PASSED!");
      IO.New_Line;
      IO.Put_Line ("=== Registration Summary ===");
      IO.Put_Line ("  Age:  " & Trim (Types.Age_Type'Image (Age_Value), Ada.Strings.Left));
      IO.Put_Line ("  Port: " & Trim (Types.Port_Number'Image (Port_Value), Ada.Strings.Left));
      IO.Put_Line ("  Role literal: " & Types.User_Role'Image (Role_Value));
      IO.Put_Line ("  Role CLI value: " & Role_Str);
   end Handle_Registration;

end Validation_App_Handler;
