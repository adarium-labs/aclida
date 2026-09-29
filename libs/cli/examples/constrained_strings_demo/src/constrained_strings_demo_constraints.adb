-------------------------------------------------------------------------------
--  Aclida CLI - Constrained Strings Demo Constraint Builder Body
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with String_Types; use String_Types;
with Constrained_Strings_Demo_Types;

package body Constrained_Strings_Demo_Constraints is

   package Types renames Constrained_Strings_Demo_Types;

   ---------------------------------------------------------------------------
   --  Constraint_Builder condition constructors               @relation(FUNC-CS-008)
   --
   --  Each function creates a Constraint_Builder for a captured handle and
   --  calls one of its builder operations to produce a Condition_Ref.
   --  The returned reference is suitable for use in typed validation rules.
   ---------------------------------------------------------------------------

   function Format_Equals_Json return Condition_Ref is
      --  1. Obtain a Constraint_Builder bound to the format option handle.
      Builder : constant Strings.Constraint_Builder := Strings.Constraints (Types.Format_Option);
   begin
      --  2. Call Equals to produce a condition: format option = "json".
      return Strings.Equals (Builder, Value => To_String_Type ("json"));
   end Format_Equals_Json;

   function Tag_Name_Starts_With_Svc return Condition_Ref is
      Builder : constant Strings.Constraint_Builder := Strings.Constraints (Types.Tag_Name_Arg);
   begin
      --  Condition: tag name begins with "svc-".
      return Strings.Starts_With (Builder, Prefix => To_String_Type ("svc-"));
   end Tag_Name_Starts_With_Svc;

   function Username_Length_In_Range return Condition_Ref is
      Builder : constant Strings.Constraint_Builder := Strings.Constraints (Types.Username_Arg);
   begin
      --  Condition: 3 <= Length (username) <= 32.
      return Strings.Length_In_Range (Builder, Min_Len => 3, Max_Len => 32);
   end Username_Length_In_Range;

   ---------------------------------------------------------------------------
   --  Relationship helpers                                    @relation(FUNC-CS-009)
   --
   --  Each function uses a typed relationship helper from Strings to produce
   --  a Typed_Rule, which the demo main registers with Root.Add_Constraint.
   --  Each rule relates options of one command.
   --  All operands are captured handles (FUNC-CS-010).
   ---------------------------------------------------------------------------

   function Json_Format_Requires_Email return Typed_Rule is
      --  register: when format = "json", email must be provided.
      --  The Required_Args array lists handles that must be set.
      Required : constant Strings.Argument_Access_Array := (1 => Types.Email_Option);
   begin
      return
        Strings.When_Value_Requires
          (Option_Instance => Types.Format_Option, Expected => To_String_Type ("json"), Required_Args => Required);
   end Json_Format_Requires_Email;

   function Tmp_Tag_Forbids_Output return Typed_Rule is
      --  tag: when the tag name starts with "svc-tmp-", output must NOT be
      --  provided.
      Forbidden : constant Strings.Argument_Access_Array := (1 => Types.Output_Option);
   begin
      return
        Strings.When_Starts_With_Forbids
          (Option_Instance => Types.Tag_Name_Arg, Prefix => To_String_Type ("svc-tmp-"), Forbidden_Args => Forbidden);
   end Tmp_Tag_Forbids_Output;

   function Short_Username_Requires_Email return Typed_Rule is
      --  register: when 3 <= Length (username) <= 5, email must be provided.
      Required : constant Strings.Argument_Access_Array := (1 => Types.Email_Option);
   begin
      return
        Strings.When_Length_In_Range_Requires
          (Option_Instance => Types.Username_Arg, Min_Length => 3, Max_Length => 5, Required_Args => Required);
   end Short_Username_Requires_Email;

end Constrained_Strings_Demo_Constraints;
