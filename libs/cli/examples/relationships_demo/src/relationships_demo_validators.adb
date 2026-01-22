-------------------------------------------------------------------------------
--  Relationships Demo Validators - DEPRECATED
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  NOTE: This file is kept for reference only.
--  
--  With the NEW DECLARATIVE API, custom validators are rarely needed!
--  
--  The age restriction that previously required this custom validator
--  is now expressed as a simple declarative constraint:
--
--     use Aclida.CLI.Validation.Relationships;
--
--     Root.Add_Constraint (App,
--       Rule (Cond    => Present ("age") and 
--                        Less_Than ("age", "18") and
--                        Present ("nightclub"),
--             Eff     => Fail,
--             Message => "--nightclub requires age >= 18"));
--
--  Advantages of the new approach:
--    ✅ 30 lines of code → 1 line
--    ✅ Procedural → Declarative
--    ✅ Runtime check → Compile-time structure
--    ✅ Custom code → Standard pattern
--    ✅ Error-prone → Type-safe
--
-------------------------------------------------------------------------------

package body Relationships_Demo_Validators is

   ---------------------------------------------------------------------------
   --  Age-Based Restriction Validator (DEPRECATED - Use declarative API!)
   ---------------------------------------------------------------------------

   procedure Age_Restriction_Validator
     (Is_Present : not null Rel.Argument_Present_Function;
      Get_Value  : Rel.Argument_Value_Function;
      Result     : in Out Val.Aggregate_Result)
   is
      pragma Unreferenced (Is_Present, Get_Value, Result);
   begin
      --  This validator is no longer used.
      --  See relationships_demo.adb for the declarative equivalent.
      null;
   end Age_Restriction_Validator;

end Relationships_Demo_Validators;
