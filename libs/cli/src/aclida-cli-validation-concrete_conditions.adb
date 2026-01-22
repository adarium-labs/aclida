-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Conditions - Built-in Condition Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Standard_String_Operations;

package body Aclida.CLI.Validation.Concrete_Conditions is

   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  Present_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Present_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      return Is_Present (Ops.To_String (Self.Option_Name));
   end Evaluate;

   overriding
   function To_String (Self : Present_Condition) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("option --" & Ops.To_String (Self.Option_Name) & " is present");
   end To_String;

   overriding
   function Get_Primary_Option_Name
     (Self : Present_Condition) return String_Type
   is
   begin
      return Self.Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Absent_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Absent_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      pragma Unreferenced (Get_Value);
   begin
      return not Is_Present (Ops.To_String (Self.Option_Name));
   end Evaluate;

   overriding
   function To_String (Self : Absent_Condition) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("option --" & Ops.To_String (Self.Option_Name) & " is absent");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : Absent_Condition) return String_Type
   is
   begin
      return Self.Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  And_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : And_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
   begin
      return Self.Left.Evaluate (Is_Present, Get_Value)
         and then Self.Right.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   overriding
   function To_String (Self : And_Condition) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("(" & Ops.To_String (Self.Left.To_String) &
         ") and (" & Ops.To_String (Self.Right.To_String) & ")");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : And_Condition) return String_Type
   is
   begin
      --  Return the primary option from the left condition
      return Self.Left.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Or_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Or_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
   begin
      return Self.Left.Evaluate (Is_Present, Get_Value)
         or else Self.Right.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   overriding
   function To_String (Self : Or_Condition) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("(" & Ops.To_String (Self.Left.To_String) &
         ") or (" & Ops.To_String (Self.Right.To_String) & ")");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : Or_Condition) return String_Type
   is
   begin
      return Self.Left.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Not_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Not_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
   begin
      return not Self.Inner.Evaluate (Is_Present, Get_Value);
   end Evaluate;

   overriding
   function To_String (Self : Not_Condition) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("not (" & Ops.To_String (Self.Inner.To_String) & ")");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : Not_Condition) return String_Type
   is
   begin
      return Self.Inner.Get_Primary_Option_Name;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Always_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Always_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      return True;
   end Evaluate;

   overriding
   function To_String (Self : Always_Condition) return String_Type is
      pragma Unreferenced (Self);
   begin
      return Ops.To_Unbounded_String ("always");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : Always_Condition) return String_Type
   is
      pragma Unreferenced (Self);
   begin
      return Empty_String;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Never_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Never_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null)
      return Boolean
   is
      pragma Unreferenced (Self, Is_Present, Get_Value);
   begin
      return False;
   end Evaluate;

   overriding
   function To_String (Self : Never_Condition) return String_Type is
      pragma Unreferenced (Self);
   begin
      return Ops.To_Unbounded_String ("never");
   end To_String;

   overriding
   function Get_Primary_Option_Name
      (Self : Never_Condition) return String_Type
   is
      pragma Unreferenced (Self);
   begin
      return Empty_String;
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Factory Functions
   ---------------------------------------------------------------------------

   function Present
     (Option_Instance : Argument_Access) return Condition_Interface_Ref
   is
   begin
      return new Present_Condition'
        (Option_Name => Aclida.CLI.Arguments.Get_Name (Option_Instance));
   end Present;

   function Present
     (Option_Name : String) return Condition_Interface_Ref
   is
   begin
      return new Present_Condition'
        (Option_Name => Ops.To_Unbounded_String (Option_Name));
   end Present;

   function Absent
     (Option_Instance : Argument_Access) return Condition_Interface_Ref
   is
   begin
      return new Absent_Condition'
        (Option_Name => Aclida.CLI.Arguments.Get_Name (Option_Instance));
   end Absent;

   function Absent
     (Option_Name : String) return Condition_Interface_Ref
   is
   begin
      return new Absent_Condition'
        (Option_Name => Ops.To_Unbounded_String (Option_Name));
   end Absent;

   function Make_And_Condition
     (Left  : Condition_Interface_Ref;
      Right : Condition_Interface_Ref) return Condition_Interface_Ref
   is
   begin
      return new And_Condition'(Left => Left, Right => Right);
   end Make_And_Condition;

   function Make_Or_Condition
     (Left  : Condition_Interface_Ref;
      Right : Condition_Interface_Ref) return Condition_Interface_Ref
   is
   begin
      return new Or_Condition'(Left => Left, Right => Right);
   end Make_Or_Condition;

   function Make_Not_Condition
     (Inner : Condition_Interface_Ref) return Condition_Interface_Ref
   is
   begin
      return new Not_Condition'(Inner => Inner);
   end Make_Not_Condition;

   function Always return Condition_Interface_Ref is
   begin
      return new Always_Condition;
   end Always;

   function Never return Condition_Interface_Ref is
   begin
      return new Never_Condition;
   end Never;

end Aclida.CLI.Validation.Concrete_Conditions;
