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
--      "register: when format is 'json', the e-mail is required"
--      "tag: when the tag name starts with 'svc-tmp-', --output is forbidden"
--
--  Responsibilities:
--    * Demonstrate Strings.Constraints (handle) builder factory (FUNC-CS-008)
--    * Demonstrate Strings.Equals, Starts_With, Length_In_Range builder calls
--    * Demonstrate When_Value_Requires / When_Starts_With_Forbids helpers
--      (FUNC-CS-009)
--    * Build Typed_Rule values that the demo main registers with
--      Root.Add_Constraint, so they are enforced at runtime (a violation is
--      a usage error, exit 2). Each rule relates options of one command.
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

   --  register: when format = "json", the email option must be provided.
   --  Uses: Strings.When_Value_Requires
   function Json_Format_Requires_Email return Typed_Rule;

   --  tag: when the tag name starts with "svc-tmp-", the output option must
   --  NOT be provided (temporary services are not logged).
   --  Uses: Strings.When_Starts_With_Forbids
   function Tmp_Tag_Forbids_Output return Typed_Rule;

   --  register: when the username is short (3..5 characters), the email
   --  option is required.
   --  Uses: Strings.When_Length_In_Range_Requires
   function Short_Username_Requires_Email return Typed_Rule;

end Constrained_Strings_Demo_Constraints;
