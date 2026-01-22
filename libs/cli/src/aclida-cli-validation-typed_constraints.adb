-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Constraints - Generic Type-Safe Constraints
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Standard_String_Operations;

package body Aclida.CLI.Validation.Typed_Constraints is

   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  Helper: Get Option Name
   ---------------------------------------------------------------------------

   function Get_Option_Name (Option_Ref : Argument_Access) return String is
     (Ops.To_String (Aclida.CLI.Arguments.Get_Name (Option_Ref)));

   ---------------------------------------------------------------------------
   --  Helper: Get Typed Value from Option
   ---------------------------------------------------------------------------

   --  This is the critical function that recovers type information.
   --  Since we can't know the concrete type here, we need the caller
   --  (the typed option package) to provide a way to retrieve typed values.
   --  For now, we'll work with the string representation and parse it.
   --
   --  NOTE: This will be improved in Phase 2 when we add constraint builders
   --  to the option packages themselves.

   function Try_Get_Value
      (Option_Ref : Argument_Access;
       Is_Present : not null Cond_If.Argument_Present_Function;
       Get_Value  : Cond_If.Argument_Value_Function;
       Result     : out T) return Boolean
   is
      use type Cond_If.Argument_Value_Function;
      Option_Name : constant String := Get_Option_Name (Option_Ref);
   begin
      if not Is_Present (Option_Name) then
         return False;
      end if;

      --  For typed options, we need to access the typed value directly.
      --  This is a placeholder - will be properly implemented when we
      --  add constraint builders to option packages.
      --
      --  For now, we'll use a workaround: the Get_Value callback should
      --  return the string representation, which we parse back to T.
      --  This is not ideal but maintains compatibility during transition.

      if Get_Value /= null then
         declare
            Value_Str : constant String := Get_Value (Option_Name);
         begin
            --  This won't work generically - we need the actual typed getter
            --  Will be fixed in Phase 2
            pragma Compile_Time_Warning
              (True, "Typed value extraction needs typed accessor");
            return False;
         end;
      end if;

      return False;
   end Try_Get_Value;

   ---------------------------------------------------------------------------
   --  Typed_Comparison_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Typed_Comparison_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      Actual_Value : T;
   begin
      --  First check if option is present and get its typed value
      if not Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value) then
         return False;  --  Not present means condition is false
      end if;

      --  Perform the comparison based on comparison kind
      case Self.Comparison is
         when Lt =>
            return Actual_Value < Self.Value;
         when Le =>
            return Actual_Value <= Self.Value;
         when Gt =>
            return Actual_Value > Self.Value;
         when Ge =>
            return Actual_Value >= Self.Value;
         when Eq =>
            return Actual_Value = Self.Value;
         when Ne =>
            return Actual_Value /= Self.Value;
      end case;
   end Evaluate;

   overriding
   function To_String (Self : Typed_Comparison_Condition) return String_Type is
      Option_Name : constant String := Get_Option_Name (Self.Option_Ref);
      Operator    : constant String :=
        (case Self.Comparison is
            when Lt => "<",
            when Le => "<=",
            when Gt => ">",
            when Ge => ">=",
            when Eq => "=",
            when Ne => "/=");
      Value_Str   : constant String := Image (Self.Value);
   begin
      return Ops.To_Unbounded_String
        ("option --" & Option_Name & " " & Operator & " " & Value_Str);
   end To_String;

   overriding
   function Get_Primary_Option_Name
     (Self : Typed_Comparison_Condition) return String_Type
   is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Typed_Range_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Typed_Range_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      Actual_Value : T;
   begin
      if not Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value) then
         return False;
      end if;

      return Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value;
   end Evaluate;

   overriding
   function To_String (Self : Typed_Range_Condition) return String_Type is
      Option_Name : constant String := Get_Option_Name (Self.Option_Ref);
      Min_Str     : constant String := Image (Self.Min_Value);
      Max_Str     : constant String := Image (Self.Max_Value);
   begin
      return Ops.To_Unbounded_String
        ("option --" & Option_Name & " in range " & Min_Str & " .. " & Max_Str);
   end To_String;

   overriding
   function Get_Primary_Option_Name
     (Self : Typed_Range_Condition) return String_Type
   is
   begin
      return Aclida.CLI.Arguments.Get_Name (Self.Option_Ref);
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Condition Factory Functions
   ---------------------------------------------------------------------------

   function Make_Comparison_Condition
     (Option_Instance : Argument_Access;
      Comparison      : Comparison_Kind;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return new Typed_Comparison_Condition'
        (Option_Ref => Option_Instance,
         Comparison => Comparison,
         Value      => Value);
   end Make_Comparison_Condition;

   function Make_Less_Than_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Lt, Value);
   end Make_Less_Than_Condition;

   function Make_Less_Or_Equal_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Le, Value);
   end Make_Less_Or_Equal_Condition;

   function Make_Greater_Than_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Gt, Value);
   end Make_Greater_Than_Condition;

   function Make_Greater_Or_Equal_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Ge, Value);
   end Make_Greater_Or_Equal_Condition;

   function Make_Equals_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Eq, Value);
   end Make_Equals_Condition;

   function Make_Not_Equals_Condition
     (Option_Instance : Argument_Access;
      Value           : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Ne, Value);
   end Make_Not_Equals_Condition;

   function Make_In_Range_Condition
     (Option_Instance : Argument_Access;
      Min_Value       : T;
      Max_Value       : T) return Condition_Interface_Ref
   is
   begin
      return new Typed_Range_Condition'
        (Option_Ref => Option_Instance,
         Min_Value  => Min_Value,
         Max_Value  => Max_Value);
   end Make_In_Range_Condition;

end Aclida.CLI.Validation.Typed_Constraints;
