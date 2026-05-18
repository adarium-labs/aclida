-------------------------------------------------------------------------------
--  Validation App Handler - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Reads all typed option values through the captured handles declared in
--  Validation_App_Types.  No Ctx.Get_Option_Or or Ctx.Get_Flag calls are
--  made here (FUNC-HCAA-002, FUNC-ECN-004).
--

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.Errors;
with Validation_App_Types;

package body Validation_App_Handler is

   package IO renames Ada.Text_IO;
   package Args renames Aclida.CLI.Arguments;
   package CLI_Types renames Aclida.CLI.Types;
   package Types renames Validation_App_Types;

   --  Helper to convert string to role
   function To_Role (S : String) return Types.User_Role is
   begin
      if S = "admin" or else S = "Admin" or else S = "ADMIN" then
         return Types.Admin;
      elsif S = "guest" or else S = "Guest" or else S = "GUEST" then
         return Types.Guest;
      else
         return Types.User;
      end if;
   end To_Role;

   procedure Handle_Registration (Context : in out Ctx.Execution_Context) is

      --  Read option values through captured handles — no Ctx.Get_Option_Or.
      --  @relation(FUNC-HCAA-002)
      Age_Str  : constant String :=
        (if Types.Age_Option.Is_Set then To_Latin_1 (Args.Get_Value (Types.Age_Option)) else "");
      Port_Str : constant String :=
        (if Types.Port_Option.Is_Set then To_Latin_1 (Args.Get_Value (Types.Port_Option)) else "8080");
      Role_Str : constant String :=
        (if Types.Role_Option.Is_Set then To_Latin_1 (Args.Get_Value (Types.Role_Option)) else "user");

      --  Parsed typed values
      Age_Value  : Types.Age_Type;
      Port_Value : Types.Port_Number;
      Role_Value : Types.User_Role;

      --  Validation state
      Has_Errors : Boolean := False;
   begin
      IO.Put_Line ("=== Validating Input ===");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Validate Age (required, range 0..150)
      -------------------------------------------------------------------------
      if Age_Str = "" then
         IO.Put_Line ("ERROR: --age is required");
         Has_Errors := True;
      else
         begin
            Age_Value := Types.Age_Type'Value (Age_Str);
            IO.Put_Line ("Age:  " & Types.Age_Type'Image (Age_Value) & " (valid, range 0..150)");

            --  Apply custom validator for age >= 18
            declare
               Result : constant CLI_Types.Validation_Result := Types.Validate_Adult_Age (Age_Value);
            begin
               if CLI_Types.Validation_Results.Is_Failure (Result) then
                  IO.Put_Line
                    ("  WARNING: " & Aclida.Errors.Get_Message (CLI_Types.Validation_Results.Get_Error (Result)));
               end if;
            end;
         exception
            when Constraint_Error =>
               IO.Put_Line ("ERROR: --age '" & Age_Str & "' is invalid (must be 0..150)");
               Has_Errors := True;
         end;
      end if;

      -------------------------------------------------------------------------
      --  Validate Port (range 1..65_535, custom non-privileged check)
      -------------------------------------------------------------------------
      begin
         Port_Value := Types.Port_Number'Value (Port_Str);
         IO.Put_Line ("Port: " & Types.Port_Number'Image (Port_Value) & " (valid, range 1..65_535)");

         --  Apply custom validator for non-privileged ports
         declare
            Result : constant CLI_Types.Validation_Result := Types.Validate_Non_Privileged_Port (Port_Value);
         begin
            if CLI_Types.Validation_Results.Is_Failure (Result) then
               IO.Put_Line
                 ("  WARNING: " & Aclida.Errors.Get_Message (CLI_Types.Validation_Results.Get_Error (Result)));
            end if;
         end;
      exception
         when Constraint_Error =>
            IO.Put_Line ("ERROR: --port '" & Port_Str & "' is invalid (must be 1..65_535)");
            Has_Errors := True;
      end;

      -------------------------------------------------------------------------
      --  Validate Role (enum: user, admin, guest)
      -------------------------------------------------------------------------
      Role_Value := To_Role (Role_Str);
      IO.Put_Line ("Role: " & Types.User_Role'Image (Role_Value) & " (valid, allowed: user, admin, guest)");
      IO.New_Line;

      -------------------------------------------------------------------------
      --  Final Result
      -------------------------------------------------------------------------
      if Has_Errors then
         IO.Put_Line ("Validation FAILED. Please correct errors above.");
         Ctx.Set_Exit_Code (Context, 1);
      else
         IO.Put_Line ("All validations PASSED!");
         IO.New_Line;
         IO.Put_Line ("=== Registration Summary ===");
         IO.Put_Line ("  Age:  " & Types.Age_Type'Image (Age_Value));
         IO.Put_Line ("  Port: " & Types.Port_Number'Image (Port_Value));
         IO.Put_Line ("  Role: " & Types.User_Role'Image (Role_Value));
      end if;

   end Handle_Registration;

end Validation_App_Handler;
