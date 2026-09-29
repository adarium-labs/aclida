-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Constraint Builder Spec
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Constrained_Strings_Demo_Constraints
--
--  Purpose:
--    Shows how to build typed validation conditions and relationship rules
--    using the Constraint_Builder and relationship helper API from
--    Aclida.CLI.Types.Constrained.Strings.
--
--    These helpers are used to compose rules such as:
--      "when format is 'json', the output path is required"
--      "when the tag name starts with 'svc-', the email option is forbidden"
--
--  Responsibilities:
--    * Demonstrate Strings.Constraints (handle) builder factory (FUNC-CS-008)
--    * Demonstrate Strings.Equals, Starts_With, Length_In_Range builder calls
--    * Demonstrate When_Value_Requires / When_Starts_With_Forbids helpers
--      (FUNC-CS-009)
--    * Build Typed_Rule values for illustration only: the demo main does not
--      register them, so they are not enforced at runtime
--
--  External Effects: None
--  Thread Safety:    Not thread-safe
--  SPARK Status:     Not Applicable (example code)

with Aclida.CLI.Validation.Condition_Interface;
with Constrained_Strings_Demo_Types;

package Constrained_Strings_Demo_Constraints is

   package Strings renames Constrained_Strings_Demo_Types.Strings;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   --  Convenience aliases for readability
   subtype Condition_Ref is Cond_If.Condition_Interface_Ref;
   subtype Typed_Rule is Strings.Typed_Rule;

   ---------------------------------------------------------------------------
   --  Constraint_Builder condition constructors                      @relation(FUNC-CS-008)
   ---------------------------------------------------------------------------

   --  Returns a condition that is true when the format option equals "json".
   --  Uses: Strings.Constraints (handle).Equals (value)
   function Format_Equals_Json return Condition_Ref;

   --  Returns a condition that is true when the tag name starts with "svc-".
   --  Uses: Strings.Constraints (handle).Starts_With (prefix)
   function Tag_Name_Starts_With_Svc return Condition_Ref;

   --  Returns a condition that is true when the username length is 3..32.
   --  Uses: Strings.Constraints (handle).Length_In_Range (min, max)
   function Username_Length_In_Range return Condition_Ref;

   ---------------------------------------------------------------------------
   --  Relationship helpers                                            @relation(FUNC-CS-009)
   ---------------------------------------------------------------------------

   --  When format = "json", the output option must be provided.
   --  Uses: Strings.When_Value_Requires
   function Json_Format_Requires_Output return Typed_Rule;

   --  When tag name starts with "svc-", the email option must NOT be provided.
   --  Uses: Strings.When_Starts_With_Forbids
   function Svc_Tag_Forbids_Email return Typed_Rule;

   --  When username length is in 3..32, the format option is required.
   --  Uses: Strings.When_Length_In_Range_Requires
   function Long_Username_Requires_Format return Typed_Rule;

end Constrained_Strings_Demo_Constraints;
