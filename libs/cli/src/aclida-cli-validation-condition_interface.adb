-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Condition_Interface - Involved arguments (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-DIAG-007)

package body Aclida.CLI.Validation.Condition_Interface is

   use type Aclida.CLI.Arguments.Nullable_Argument_Access;

   ---------------------------------------------------------------------------
   --  Obsolescent interface defaults (T8)
   ---------------------------------------------------------------------------

   --  The neutral default saves application condition types from implementing
   --  it.  It returns the condition's own description instead of the empty
   --  string, so a non-overriding application condition still contributes a
   --  usable name to Concrete_Conditions.Rule_Text's presence elision
   --  (RRG-F1).  The concrete conditions override it for source compatibility.
   function Get_Primary_Option_Name (Self : Condition_Interface) return String_Type is
   begin
      --  The view conversion to the class-wide type makes the call
      --  dispatching: a direct call on the abstract type is static and
      --  illegal (RM 3.9.3).
      return To_String (Condition_Interface'Class (Self));
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Three-valued evaluation default (Track 2 A14)
   ---------------------------------------------------------------------------

   --  The neutral default maps the boolean Evaluate to a definite outcome.
   --  A condition that reads a value overrides this primitive; the default
   --  keeps application-defined conditions (which override only Evaluate)
   --  compiling and evaluating exactly as before.
   function Evaluate_Outcome
     (Self              : Condition_Interface;
      Is_Present        : not null Argument_Present_Function;
      Get_Value         : Argument_Value_Function := null;
      Conversion_Failed : Argument_Conversion_Failed_Function := null) return Condition_Outcome
   is
      pragma Unreferenced (Conversion_Failed);
   begin
      return
        (if Evaluate (Condition_Interface'Class (Self), Is_Present, Get_Value)
         then Condition_True
         else Condition_False);
   end Evaluate_Outcome;

   procedure Add (List : in out Involvement_List; Arg : Argument_Access; Role : Involvement_Role) is
      Handle : constant Aclida.CLI.Arguments.Nullable_Argument_Access :=
        Aclida.CLI.Arguments.Nullable_Argument_Access (Arg);
   begin
      for K in 1 .. List.Count loop
         if List.Items (K).Arg = Handle and then List.Items (K).Role = Role then
            return;
         end if;
      end loop;
      if List.Count < MAX_INVOLVED then
         List.Count := List.Count + 1;
         List.Items (List.Count) := (Arg => Handle, Role => Role);
      end if;
   end Add;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   procedure Describe_Into (Condition : Condition_Interface'Class; Into : in out Rule_Node_List; Root : out Positive) is
      Before : constant Natural := Natural (Rule_Node_Vectors.Length (Into));
   begin
      Describe (Condition, Into);
      if Natural (Rule_Node_Vectors.Length (Into)) = Before then
         Append_Leaf (Into, Op_Unknown);
      end if;
      Root := Rule_Node_Vectors.Last_Index (Into);
   end Describe_Into;

   procedure Describe_Ref (Condition : Condition_Interface_Ref; Into : in out Rule_Node_List; Root : out Positive) is
   begin
      if Condition = null then
         Append_Leaf (Into, Op_Unknown);
         Root := Rule_Node_Vectors.Last_Index (Into);
      else
         Describe_Into (Condition.all, Into, Root);
      end if;
   end Describe_Ref;

   procedure Append_Leaf
     (Into  : in out Rule_Node_List;
      Op    : Rule_Op;
      Arg   : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Value : String_Type := Empty_String;
      Upper : String_Type := Empty_String;
      Count : Natural := 0)
   is
      Node : Rule_Node := (Op => Op, others => <>);
   begin
      if Arg /= null then
         Handle_Vectors.Append (Node.Args, Argument_Access (Arg));
      end if;
      if Count >= 1 then
         Image_Vectors.Append (Node.Values, Value);
      end if;
      if Count >= 2 then
         Image_Vectors.Append (Node.Values, Upper);
      end if;
      Rule_Node_Vectors.Append (Into, Node);
   end Append_Leaf;

   procedure Append_Composite (Into : in out Rule_Node_List; Op : Rule_Op; Left : Positive; Right : Natural := 0) is
      Node : Rule_Node := (Op => Op, others => <>);
   begin
      Index_Vectors.Append (Node.Children, Left);
      if Right > 0 then
         Index_Vectors.Append (Node.Children, Right);
      end if;
      Rule_Node_Vectors.Append (Into, Node);
   end Append_Composite;

end Aclida.CLI.Validation.Condition_Interface;
