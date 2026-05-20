-------------------------------------------------------------------------------
--  Validation App Types - Custom Validator Implementations
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Validation_App_Types is

   package Types renames Aclida.CLI.Types;

   procedure Register_Validators is
   begin
      Age_Options.Add_Validator (Age_Option, Validate_Adult_Age'Access);
      Port_Options.Add_Validator (Port_Option, Validate_Non_Privileged_Port'Access);
   end Register_Validators;

   function Validate_Adult_Age (Value : Age_Type) return Types.Validation_Result is
   begin
      if Value < 18 then
         return Types.Validation_Failure (To_String_Type ("Age must be at least 18 for registration"));
      end if;
      return Types.Validation_Success;
   end Validate_Adult_Age;

   function Validate_Non_Privileged_Port (Value : Port_Number) return Types.Validation_Result is
   begin
      if Value <= 1024 then
         return Types.Validation_Failure (To_String_Type ("Ports 1-1024 require root privileges"));
      end if;
      return Types.Validation_Success;
   end Validate_Non_Privileged_Port;

begin
   Role_Options.Configure_Representation
     (Prefix => To_String_Type ("role_"), Suffix => To_String_Type ("_enum"));
   Role_Options.Set_Value_Representation (Role_Administrator_Enum, To_String_Type ("admin-user"));

end Validation_App_Types;
