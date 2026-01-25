-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Effects - Built-in Effect Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Standard_String_Operations;
with Ada.Strings.Unbounded;

package body Aclida.CLI.Validation.Concrete_Effects is

   package Ops renames Aclida.Standard_String_Operations;
   package UB renames Ada.Strings.Unbounded;

   ---------------------------------------------------------------------------
   --  Helper: Create Argument List String
   ---------------------------------------------------------------------------

   function Format_Argument_List
     (Arguments : String_Type_Array;
      Count     : Natural) return String
   is
      use UB;
      Result : Unbounded_String := Null_Unbounded_String;
   begin
      for I in 1 .. Count loop
         if I > 1 then
            if I = Count then
               Append (Result, " and ");
            else
               Append (Result, ", ");
            end if;
         end if;
         Append (Result, "--" & Ops.To_String (Arguments (I)));
      end loop;
      return To_String (Result);
   end Format_Argument_List;

   ---------------------------------------------------------------------------
   --  Must_Have_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      use UB;
      pragma Unreferenced (Get_Value);
      Missing : Unbounded_String := Null_Unbounded_String;
      Missing_Count : Natural := 0;
   begin
      --  Check which required arguments are missing
      for I in 1 .. Self.Count loop
         if not Is_Present (Ops.To_String (Self.Arguments (I))) then
            if Missing_Count > 0 then
               Append (Missing, ", ");
            end if;
            Append (Missing, "--" & Ops.To_String (Self.Arguments (I)));
            Missing_Count := Missing_Count + 1;
         end if;
      end loop;

      --  If any are missing, return failure
      if Missing_Count > 0 then
         declare
            Plural : constant String :=
              (if Missing_Count > 1 then "s" else "");
            Verb : constant String :=
              (if Missing_Count > 1 then "are" else "is");
         begin
            return Aclida.CLI.Validation.Validation_Failure
              ("Required option" & Plural & " " &
               Ops.To_String (Missing) & " " & Verb & " missing");
         end;
      end if;

      return Aclida.CLI.Validation.Validation_Success;
   end Evaluate;

   overriding
   function To_String (Self : Must_Have_Effect) return String_Type is
   begin
      if Self.Count = 0 then
         return Ops.To_Unbounded_String ("no requirements");
      elsif Self.Count = 1 then
         return Ops.To_Unbounded_String
           ("option --" & Ops.To_String (Self.Arguments (1)) &
            " must be present");
      else
         return Ops.To_Unbounded_String
           ("options " & Format_Argument_List (Self.Arguments, Self.Count) &
            " must be present");
      end if;
   end To_String;

   overriding
   function Get_Referenced_Arguments
     (Self : Must_Have_Effect) return String_Type_Array
   is
   begin
      return Self.Arguments (1 .. Self.Count);
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Must_Have_One_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Have_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      pragma Unreferenced (Get_Value);
   begin
      --  Check if at least one argument is present
      for I in 1 .. Self.Count loop
         if Is_Present (Ops.To_String (Self.Arguments (I))) then
            return Aclida.CLI.Validation.Validation_Success;
         end if;
      end loop;

      --  None present - failure
      return Aclida.CLI.Validation.Validation_Failure
        ("At least one of " &
         Format_Argument_List (Self.Arguments, Self.Count) &
         " must be present");
   end Evaluate;

   overriding
   function To_String (Self : Must_Have_One_Effect) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("at least one of " &
         Format_Argument_List (Self.Arguments, Self.Count) &
         " must be present");
   end To_String;

   overriding
   function Get_Referenced_Arguments
     (Self : Must_Have_One_Effect) return String_Type_Array
   is
   begin
      return Self.Arguments (1 .. Self.Count);
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Must_Not_Have_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Must_Not_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      pragma Unreferenced (Get_Value);
      Present_Args : Ops.Unbounded_String := UB.Null_Unbounded_String;
      Present_Count : Natural := 0;
   begin
      --  Check which forbidden arguments are present
      for I in 1 .. Self.Count loop
         if Is_Present (Ops.To_String (Self.Arguments (I))) then
            if Present_Count > 0 then
               UB.Append (Present_Args, ", ");
            end if;
            UB.Append (Present_Args, "--" & Ops.To_String (Self.Arguments (I)));
            Present_Count := Present_Count + 1;
         end if;
      end loop;

      --  If any are present, return failure
      if Present_Count > 0 then
         declare
            Plural : constant String :=
              (if Present_Count > 1 then "s" else "");
            Verb : constant String :=
              (if Present_Count > 1 then "are" else "is");
         begin
            return Aclida.CLI.Validation.Validation_Failure
              ("Forbidden option" & Plural & " " &
               Ops.To_String (Present_Args) & " " & Verb & " not allowed");
         end;
      end if;

      return Aclida.CLI.Validation.Validation_Success;
   end Evaluate;

   overriding
   function To_String (Self : Must_Not_Have_Effect) return String_Type is
   begin
      if Self.Count = 1 then
         return Ops.To_Unbounded_String
           ("option --" & Ops.To_String (Self.Arguments (1)) &
            " must not be present");
      else
         return Ops.To_Unbounded_String
           ("options " & Format_Argument_List (Self.Arguments, Self.Count) &
            " must not be present");
      end if;
   end To_String;

   overriding
   function Get_Referenced_Arguments
     (Self : Must_Not_Have_Effect) return String_Type_Array
   is
   begin
      return Self.Arguments (1 .. Self.Count);
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Fail_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Fail_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      pragma Unreferenced (Is_Present, Get_Value);
   begin
      if Ops.Length (Self.Custom_Message) > 0 then
         return Aclida.CLI.Validation.Validation_Failure
           (Ops.To_String (Self.Custom_Message));
      else
         return Aclida.CLI.Validation.Validation_Failure
           ("Constraint violation");
      end if;
   end Evaluate;

   overriding
   function To_String (Self : Fail_Effect) return String_Type is
   begin
      if Ops.Length (Self.Custom_Message) > 0 then
         return Self.Custom_Message;
      else
         return Ops.To_Unbounded_String ("unconditional failure");
      end if;
   end To_String;

   overriding
   function Get_Referenced_Arguments
     (Self : Fail_Effect) return String_Type_Array
   is
      pragma Unreferenced (Self);
      Empty : String_Type_Array (1 .. 0);
   begin
      return Empty;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  And_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : And_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      use Aclida.CLI.Validation.Single_Results;

      Left_Result  : constant Validation_Result :=
        Self.Left.Evaluate (Is_Present, Get_Value);
      Right_Result : constant Validation_Result :=
        Self.Right.Evaluate (Is_Present, Get_Value);
   begin
      --  If both succeed, return success
      if Is_Success (Left_Result) and then Is_Success (Right_Result) then
         return Aclida.CLI.Validation.Validation_Success;
      end if;

      --  Otherwise combine error messages
      if Is_Failure (Left_Result) and then Is_Failure (Right_Result) then
         declare
            Left_Err  : constant Aclida.Errors.String_Error := Get_Error (Left_Result);
            Right_Err : constant Aclida.Errors.String_Error := Get_Error (Right_Result);
            Left_Msg  : constant String := Ops.To_String (Left_Err.Message);
            Right_Msg : constant String := Ops.To_String (Right_Err.Message);
         begin
            return Aclida.CLI.Validation.Validation_Failure
              (Left_Msg & "; " & Right_Msg);
         end;
      elsif Is_Failure (Left_Result) then
         return Left_Result;
      else
         return Right_Result;
      end if;
   end Evaluate;

   overriding
   function To_String (Self : And_Effect) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("(" & Ops.To_String (Self.Left.To_String) &
         ") and (" & Ops.To_String (Self.Right.To_String) & ")");
   end To_String;

   overriding
   function Get_Referenced_Arguments
      (Self : And_Effect) return String_Type_Array
   is
      use type Eff_If.String_Type_Array;
      Left_Args  : constant String_Type_Array :=
        Self.Left.Get_Referenced_Arguments;
      Right_Args : constant String_Type_Array :=
        Self.Right.Get_Referenced_Arguments;
   begin
      --  Combine both arrays
      return Left_Args & Right_Args;
   end Get_Referenced_Arguments;

   ---------------------------------------------------------------------------
   --  Factory Functions
   ---------------------------------------------------------------------------

   function Must_Have
     (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is
      Effect : Must_Have_Effect;
   begin
      Effect.Count := Required_Arguments'Length;
      for I in Required_Arguments'Range loop
         Effect.Arguments (I - Required_Arguments'First + 1) :=
           Args.Get_Name (Required_Arguments (I));
      end loop;
      return new Must_Have_Effect'(Effect);
   end Must_Have;

   function Must_Have_One
     (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is
      Effect : Must_Have_One_Effect;
   begin
      Effect.Count := Required_Arguments'Length;
      for I in Required_Arguments'Range loop
         Effect.Arguments (I - Required_Arguments'First + 1) :=
           Args.Get_Name (Required_Arguments (I));
      end loop;
      return new Must_Have_One_Effect'(Effect);
   end Must_Have_One;

   function Must_Not_Have
     (Forbidden_Arguments : Argument_Access_Array) return Effect_Interface_Ref
   is
      Effect : Must_Not_Have_Effect;
   begin
      Effect.Count := Forbidden_Arguments'Length;
      for I in Forbidden_Arguments'Range loop
         Effect.Arguments (I - Forbidden_Arguments'First + 1) :=
           Args.Get_Name (Forbidden_Arguments (I));
      end loop;
      return new Must_Not_Have_Effect'(Effect);
   end Must_Not_Have;

   function Fail return Effect_Interface_Ref is
   begin
      return new Fail_Effect;
   end Fail;

   function Fail_With_Message (Message : String) return Effect_Interface_Ref is
   begin
      return new Fail_Effect'(Custom_Message => Ops.To_Unbounded_String (Message));
   end Fail_With_Message;

   function Make_And_Effect
     (Left  : Effect_Interface_Ref;
      Right : Effect_Interface_Ref) return Effect_Interface_Ref
   is
   begin
      return new And_Effect'(Left => Left, Right => Right);
   end Make_And_Effect;

   ---------------------------------------------------------------------------
   --  Or_Effect Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Or_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null)
      return Validation_Result
   is
      use Aclida.CLI.Validation.Single_Results;

      Left_Result  : constant Validation_Result :=
        Self.Left.Evaluate (Is_Present, Get_Value);
      Right_Result : constant Validation_Result :=
        Self.Right.Evaluate (Is_Present, Get_Value);
   begin
      --  If either succeeds, return success
      if Is_Success (Left_Result) or else Is_Success (Right_Result) then
         return Aclida.CLI.Validation.Validation_Success;
      end if;

      --  Both failed - combine error messages
      declare
         Left_Err  : constant Aclida.Errors.String_Error := Get_Error (Left_Result);
         Right_Err : constant Aclida.Errors.String_Error := Get_Error (Right_Result);
         Left_Msg  : constant String := Ops.To_String (Left_Err.Message);
         Right_Msg : constant String := Ops.To_String (Right_Err.Message);
      begin
         return Aclida.CLI.Validation.Validation_Failure
           ("At least one of the following must be satisfied: (" &
            Left_Msg & ") or (" & Right_Msg & ")");
      end;
   end Evaluate;

   overriding
   function To_String (Self : Or_Effect) return String_Type is
   begin
      return Ops.To_Unbounded_String
        ("(" & Ops.To_String (Self.Left.To_String) &
         ") or (" & Ops.To_String (Self.Right.To_String) & ")");
   end To_String;

   overriding
   function Get_Referenced_Arguments
      (Self : Or_Effect) return String_Type_Array
   is
      use type Eff_If.String_Type_Array;
      Left_Args  : constant String_Type_Array :=
        Self.Left.Get_Referenced_Arguments;
      Right_Args : constant String_Type_Array :=
        Self.Right.Get_Referenced_Arguments;
   begin
      --  Combine both arrays
      return Left_Args & Right_Args;
   end Get_Referenced_Arguments;

   function Make_Or_Effect
     (Left  : Effect_Interface_Ref;
      Right : Effect_Interface_Ref) return Effect_Interface_Ref
   is
   begin
      return new Or_Effect'(Left => Left, Right => Right);
   end Make_Or_Effect;

end Aclida.CLI.Validation.Concrete_Effects;
