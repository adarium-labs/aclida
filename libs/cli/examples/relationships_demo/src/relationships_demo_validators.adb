-------------------------------------------------------------------------------
--  Relationships Demo Validators - Custom Validation Functions Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

package body Relationships_Demo_Validators is

   ---------------------------------------------------------------------------
   --  Age-Based Restriction Validator
   ---------------------------------------------------------------------------

   procedure Age_Restriction_Validator
     (Is_Present : not null Rel.Argument_Present_Function;
      Get_Value  : Rel.Argument_Value_Function;
      Result     : in Out Val.Aggregate_Result)
   is
      Age_Str : constant String := Get_Value ("age");
      Age     : Natural;
   begin
      --  Only validate if age was provided and nightclub flag is set
      if Age_Str'Length > 0 and then Is_Present ("nightclub") then
         Age := Natural'Value (Age_Str);
         if Age < 18 then
            Val.Add_Error
              (Result,
               "--nightclub is not allowed when --age is less than 18");
         end if;
      end if;
   exception
      when Constraint_Error =>
         --  Invalid age value, skip validation (handled by type validator)
         null;
   end Age_Restriction_Validator;

end Relationships_Demo_Validators;
