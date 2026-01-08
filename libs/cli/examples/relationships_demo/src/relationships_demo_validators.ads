-------------------------------------------------------------------------------
--  Relationships Demo Validators - Custom Validation Functions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This package provides custom validator functions for the relationships_demo
--  example, demonstrating complex business logic validation that can't be
--  expressed with simple pairwise rules.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Relationships;

package Relationships_Demo_Validators is

   package Val renames Aclida.CLI.Validation;
   package Rel renames Aclida.CLI.Validation.Relationships;

   ---------------------------------------------------------------------------
   --  Age-Based Restriction Validator
   ---------------------------------------------------------------------------
   --  This validator enforces age-based restrictions:
   --  If --age < 18 and --nightclub is set, validation fails.
   --
   --  This demonstrates complex business logic that can't be expressed
   --  with simple pairwise rules (Requires, Conflicts, etc.)

   procedure Age_Restriction_Validator
     (Is_Present : not null Rel.Argument_Present_Function;
      Get_Value  : Rel.Argument_Value_Function;
      Result     : in out Val.Aggregate_Result);

end Relationships_Demo_Validators;
