-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Enumerations - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Characters.Handling;
with Ada.Containers;
with Aclida.Errors;
with Aclida.CLI.Validation.Typed_Constraints;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.Standard_String_Operations;

package body Aclida.CLI.Types.Constrained.Enumerations is

   use type Ada.Containers.Count_Type;

   ---------------------------------------------------------------------------
   --  Internal: Apply all validators
   ---------------------------------------------------------------------------

   function Apply_Validators
     (Arg   : access Enum_Argument'Class;
      Value : T) return Validation_Result
   is
   begin
      --  First apply the type-level validator if set
      if Arg.Type_Validator /= null then
         declare
            Result : constant Validation_Result := Arg.Type_Validator (Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               return Result;
            end if;
         end;
      end if;

      --  Then apply instance validators in order
      for I in 1 .. Natural (Validator_Vectors.Length (Arg.Validators)) loop
         declare
            Validator : constant Validator_Function :=
              Validator_Vectors.Element (Arg.Validators, I);
            Result : constant Validation_Result := Validator (Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               return Result;
            end if;
         end;
      end loop;

      return Validation_Success;
   end Apply_Validators;

   function Apply_Validators_Option
     (Arg   : access Enum_Option'Class;
      Value : T) return Validation_Result
   is
   begin
      if Arg.Type_Validator /= null then
         declare
            Result : constant Validation_Result := Arg.Type_Validator (Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               return Result;
            end if;
         end;
      end if;

      for I in 1 .. Natural (Validator_Vectors.Length (Arg.Validators)) loop
         declare
            Validator : constant Validator_Function :=
              Validator_Vectors.Element (Arg.Validators, I);
            Result : constant Validation_Result := Validator (Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               return Result;
            end if;
         end;
      end loop;

      return Validation_Success;
   end Apply_Validators_Option;

   ---------------------------------------------------------------------------
   --  Argument/Option Creation
   ---------------------------------------------------------------------------

   function Create_Argument
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Required_Single_Arity) return Argument_Access
   is
      Result : constant Enum_Argument_Access := new Enum_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      return Argument_Access (Result);
   end Create_Argument;

   function Create_Argument
     (Name        : String_Type;
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Required_Single_Arity;
      Default     : T) return Argument_Access
   is
      Result : constant Enum_Argument_Access := new Enum_Argument;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Argument;

   function Create_Option
     (Long_Name   : String_Type;
      Short_Name  : Character := Character'Val (0);
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Optional_Single_Arity) return Argument_Access
   is
      Result : constant Enum_Option_Access := new Enum_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Long_Name);
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      return Argument_Access (Result);
   end Create_Option;

   function Create_Option
     (Long_Name   : String_Type;
      Short_Name  : Character := Character'Val (0);
      Description : String_Type := Empty_String;
      Arity_In    : Aclida.CLI.Arity.Arity :=
        Aclida.CLI.Arguments.Optional_Single_Arity;
      Default     : T) return Argument_Access
   is
      Result : constant Enum_Option_Access := new Enum_Option;
   begin
      Aclida.CLI.Arguments.Set_Name (Result.all, Long_Name);
      Aclida.CLI.Arguments.Set_Short_Name (Result.all, Short_Name);
      Aclida.CLI.Arguments.Set_Description (Result.all, Description);
      Aclida.CLI.Arguments.Set_Arity (Result.all, Arity_In);
      Value_Vectors.Append (Result.Default_Values, Default);
      return Argument_Access (Result);
   end Create_Option;

   ---------------------------------------------------------------------------
   --  Typed Value Access
   ---------------------------------------------------------------------------

   function Has_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames
              Enum_Argument'Class (Arg.all);
         begin
            return Value_Vectors.Length (Enum_Arg.Typed_Values) > 0
              or else Value_Vectors.Length (Enum_Arg.Default_Values) > 0;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames
              Enum_Option'Class (Arg.all);
         begin
            return Value_Vectors.Length (Enum_Opt.Typed_Values) > 0
              or else Value_Vectors.Length (Enum_Opt.Default_Values) > 0;
         end;
      else
         return False;
      end if;
   end Has_Value;

   function Value_Count (Arg : Argument_Access) return Natural is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames
              Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Enum_Arg.Typed_Values));
            else
               return Natural (Value_Vectors.Length (Enum_Arg.Default_Values));
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames
              Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Natural (Value_Vectors.Length (Enum_Opt.Typed_Values));
            else
               return Natural (Value_Vectors.Length (Enum_Opt.Default_Values));
            end if;
         end;
      else
         return 0;
      end if;
   end Value_Count;

   function Get_Value (Arg : Argument_Access) return T is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames
              Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Enum_Arg.Typed_Values);
            else
               return Value_Vectors.First_Element (Enum_Arg.Default_Values);
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames
              Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Value_Vectors.First_Element (Enum_Opt.Typed_Values);
            else
               return Value_Vectors.First_Element (Enum_Opt.Default_Values);
            end if;
         end;
      else
         raise Constraint_Error with "Not an enumeration argument";
      end if;
   end Get_Value;

   function Get_Values (Arg : Argument_Access) return Value_Vector is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames
              Enum_Argument'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Arg.Typed_Values) > 0 then
               return Enum_Arg.Typed_Values;
            else
               return Enum_Arg.Default_Values;
            end if;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames
              Enum_Option'Class (Arg.all);
         begin
            if Value_Vectors.Length (Enum_Opt.Typed_Values) > 0 then
               return Enum_Opt.Typed_Values;
            else
               return Enum_Opt.Default_Values;
            end if;
         end;
      else
         return Value_Vectors.Empty_Vector;
      end if;
   end Get_Values;

   function Get_Value_At (Arg : Argument_Access; Index : Positive) return T is
      Values : constant Value_Vector := Get_Values (Arg);
   begin
      return Value_Vectors.Element (Values, Index);
   end Get_Value_At;

   ---------------------------------------------------------------------------
   --  Typed Accessors for Constraint System
   ---------------------------------------------------------------------------

   function Has_Typed_Value (Arg : Argument_Access) return Boolean is
   begin
      if Arg.all in Enum_Argument'Class then
         declare
            Enum_Arg : Enum_Argument'Class renames
              Enum_Argument'Class (Arg.all);
         begin
            return Value_Vectors.Length (Enum_Arg.Typed_Values) > 0
              or else Value_Vectors.Length (Enum_Arg.Default_Values) > 0;
         end;
      elsif Arg.all in Enum_Option'Class then
         declare
            Enum_Opt : Enum_Option'Class renames
              Enum_Option'Class (Arg.all);
         begin
            return Value_Vectors.Length (Enum_Opt.Typed_Values) > 0
              or else Value_Vectors.Length (Enum_Opt.Default_Values) > 0;
         end;
      else
         return False;
      end if;
   end Has_Typed_Value;

   function Get_Typed_Value (Arg : Argument_Access) return T is
   begin
      return Get_Value (Arg);
   end Get_Typed_Value;

   ---------------------------------------------------------------------------
   --  Validator Registration
   ---------------------------------------------------------------------------

   procedure Add_Validator
     (Arg       : Argument_Access;
      Validator : not null Validator_Function)
   is
   begin
      if Arg.all in Enum_Argument'Class then
         Validator_Vectors.Append
           (Enum_Argument'Class (Arg.all).Validators, Validator);
      elsif Arg.all in Enum_Option'Class then
         Validator_Vectors.Append
           (Enum_Option'Class (Arg.all).Validators, Validator);
      end if;
   end Add_Validator;

   procedure Set_Type_Validator
     (Arg       : Argument_Access;
      Validator : Type_Validator_Access)
   is
   begin
      if Arg.all in Enum_Argument'Class then
         Enum_Argument'Class (Arg.all).Type_Validator := Validator;
      elsif Arg.all in Enum_Option'Class then
         Enum_Option'Class (Arg.all).Type_Validator := Validator;
      end if;
   end Set_Type_Validator;

   ---------------------------------------------------------------------------
   --  Enumeration Information
   ---------------------------------------------------------------------------

   function Valid_Values_Description return String_Type is
      --  Build a comma-separated list of valid enumeration values
      Max_Enum_Values : constant := 256;
      Max_Result_Length : constant := Max_Enum_Values * 68;

      Result : String (1 .. Max_Result_Length);
      Pos    : Natural := 0;
      First  : Boolean := True;
   begin
      for E in T'First .. T'Last loop
         declare
            Img : constant String := T'Image (E);
            Lower_Img : String := Img;
         begin
            for I in Lower_Img'Range loop
               Lower_Img (I) := Ada.Characters.Handling.To_Lower (Lower_Img (I));
            end loop;

            if not First then
               if Pos + 2 <= Max_Result_Length then
                  Result (Pos + 1 .. Pos + 2) := ", ";
                  Pos := Pos + 2;
               end if;
            end if;

            if Pos + Lower_Img'Length <= Max_Result_Length then
               Result (Pos + 1 .. Pos + Lower_Img'Length) := Lower_Img;
               Pos := Pos + Lower_Img'Length;
            end if;

            First := False;
         end;
      end loop;

      return To_String_Type (Result (1 .. Pos));
   end Valid_Values_Description;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Helpers
   ---------------------------------------------------------------------------

   function Value_String (Value : T) return String is
      Img : constant String := T'Image (Value);
      Result : String := Img;
   begin
      --  Convert to lowercase for consistency with enum parsing
      for I in Result'Range loop
         Result (I) := Ada.Characters.Handling.To_Lower (Result (I));
      end loop;
      return Result;
   end Value_String;

   ---------------------------------------------------------------------------
   --  Type-Safe Rule Procedures
   ---------------------------------------------------------------------------

   procedure Add_Requires_If_All
     (Root         : Root_Command_Access;
      Option_Name  : String;
      Option_Value : T;
      Targets      : Rel.Target_Array)
   is
   begin
      Aclida.CLI.Commands.Root_Command.Add_Requires_If_All
        (Root, Option_Name, Value_String (Option_Value), Targets);
   end Add_Requires_If_All;

   procedure Add_Conflicts_If
     (Root         : Root_Command_Access;
      Option_Name  : String;
      Option_Value : T;
      Target       : String)
   is
   begin
      Aclida.CLI.Commands.Root_Command.Add_Conflicts_If
        (Root, Option_Name, Value_String (Option_Value), Target);
   end Add_Conflicts_If;

   procedure Add_Requires_If
     (Root         : Root_Command_Access;
      Option_Name  : String;
      Option_Value : T;
      Target       : String)
   is
   begin
      Aclida.CLI.Commands.Root_Command.Add_Requires_If
        (Root, Option_Name, Value_String (Option_Value), Target);
   end Add_Requires_If;

   ---------------------------------------------------------------------------
   --  Enum_Argument Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Enum_Argument) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg   : in out Enum_Argument;
      Value : String_Type)
   is
      Input : constant String := To_Latin_1 (Value);
      Parsed_Value : T;
   begin
      --  Call parent to store string value
      Aclida.CLI.Arguments.Add_Value_From_String
        (Aclida.CLI.Arguments.Argument (Arg), Value);

      --  Parse the enumeration value (T'Value is case-insensitive)
      begin
         Parsed_Value := T'Value (Input);
      exception
         when Constraint_Error =>
            raise Constraint_Error with
              "Invalid enumeration value: '" & Input & "'. " &
              "Valid values are: " & To_Latin_1 (Valid_Values_Description);
      end;

      --  Store typed value
      Value_Vectors.Append (Arg.Typed_Values, Parsed_Value);
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Enum_Argument) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Argument (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
   end Reset;

   overriding
   procedure Validate (Arg : access Enum_Argument) is
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Arg.Typed_Values)) loop
         declare
            Value : constant T := Value_Vectors.Element (Arg.Typed_Values, I);
            Result : constant Validation_Result := Apply_Validators (Arg, Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               raise Constraint_Error with
                 "Validation failed: " &
                 Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result));
            end if;
         end;
      end loop;
   end Validate;

   overriding
   function Get_Allowed_Values_Description
     (Arg : Enum_Argument) return String_Type
   is
      pragma Unreferenced (Arg);
   begin
      return Valid_Values_Description;
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String
     (Arg : access Enum_Argument) return String_Type
   is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         declare
            Val : constant T := Value_Vectors.First_Element (Arg.Default_Values);
            Img : constant String := T'Image (Val);
            Lower_Img : String := Img;
         begin
            for I in Lower_Img'Range loop
               Lower_Img (I) := Ada.Characters.Handling.To_Lower (Lower_Img (I));
            end loop;
            return To_String_Type (Lower_Img);
         end;
      else
         return Empty_String;
      end if;
   end Get_Default_Value_As_String;

   ---------------------------------------------------------------------------
   --  Enum_Option Overrides
   ---------------------------------------------------------------------------

   overriding
   function Is_Set (Arg : access Enum_Option) return Boolean is
   begin
      return Value_Vectors.Length (Arg.Typed_Values) > 0;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Arg   : in out Enum_Option;
      Value : String_Type)
   is
      Input : constant String := To_Latin_1 (Value);
      Parsed_Value : T;
   begin
      --  Call parent to store string value
      Aclida.CLI.Arguments.Add_Value_From_String
        (Aclida.CLI.Arguments.Option (Arg), Value);

      --  Parse the enumeration value
      begin
         Parsed_Value := T'Value (Input);
      exception
         when Constraint_Error =>
            raise Constraint_Error with
              "Invalid enumeration value: '" & Input & "'. " &
              "Valid values are: " & To_Latin_1 (Valid_Values_Description);
      end;

      --  Store typed value
      Value_Vectors.Append (Arg.Typed_Values, Parsed_Value);
   end Add_Value_From_String;

   overriding
   procedure Reset (Arg : in out Enum_Option) is
   begin
      Aclida.CLI.Arguments.Reset (Aclida.CLI.Arguments.Option (Arg));
      Value_Vectors.Clear (Arg.Typed_Values);
   end Reset;

   overriding
   procedure Validate (Arg : access Enum_Option) is
   begin
      for I in 1 .. Natural (Value_Vectors.Length (Arg.Typed_Values)) loop
         declare
            Value : constant T := Value_Vectors.Element (Arg.Typed_Values, I);
            Result : constant Validation_Result :=
              Apply_Validators_Option (Arg, Value);
         begin
            if Validation_Results.Is_Failure (Result) then
               raise Constraint_Error with
                 "Validation failed: " &
                 Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result));
            end if;
         end;
      end loop;
   end Validate;

   overriding
   function Get_Allowed_Values_Description
     (Arg : Enum_Option) return String_Type
   is
      pragma Unreferenced (Arg);
   begin
      return Valid_Values_Description;
   end Get_Allowed_Values_Description;

   overriding
   function Get_Default_Value_As_String
     (Arg : access Enum_Option) return String_Type
   is
   begin
      if Value_Vectors.Length (Arg.Default_Values) > 0 then
         declare
            Val : constant T := Value_Vectors.First_Element (Arg.Default_Values);
            Img : constant String := T'Image (Val);
            Lower_Img : String := Img;
         begin
            for I in Lower_Img'Range loop
               Lower_Img (I) := Ada.Characters.Handling.To_Lower (Lower_Img (I));
            end loop;
            return To_String_Type (Lower_Img);
         end;
      else
         return Empty_String;
      end if;
   end Get_Default_Value_As_String;

   ---------------------------------------------------------------------------
   --  Constraint Builder Implementation
   ---------------------------------------------------------------------------

   --  Image function for enum values
   function Image (Value : T) return String is
   begin
      return T'Image (Value);
   end Image;

   --  For enums, we only use Equals and Not_Equals, but we need all comparison
   --  operators for the generic instantiation. We'll provide dummy implementations.
   function Enum_Less_Than (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Less_Than;

   function Enum_Greater_Than (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Greater_Than;

   function Enum_Less_Or_Equal (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Less_Or_Equal;

   function Enum_Greater_Or_Equal (Left, Right : T) return Boolean is
      pragma Unreferenced (Left, Right);
   begin
      return False;  --  Not meaningful for enums
   end Enum_Greater_Or_Equal;

   package Enum_Typed_Constraints is new Aclida.CLI.Validation.Typed_Constraints
     (T               => T,
      Image           => Image,
      "<"             => Enum_Less_Than,
      ">"             => Enum_Greater_Than,
      "<="            => Enum_Less_Or_Equal,
      ">="            => Enum_Greater_Or_Equal,
      Has_Typed_Value => Has_Typed_Value,
      Get_Typed_Value => Get_Typed_Value);

   function Constraints
     (Option_Instance : Argument_Access) return Constraint_Builder
   is
   begin
      return Constraint_Builder'(Option_Ref => Option_Instance);
   end Constraints;

   function Equals
     (Self  : Constraint_Builder;
      Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref
   is
   begin
      return Enum_Typed_Constraints.Make_Equals_Condition
        (Option_Instance => Self.Option_Ref,
         Value           => Value);
   end Equals;

   function Not_Equals
     (Self  : Constraint_Builder;
      Value : T) return Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref
   is
   begin
      return Enum_Typed_Constraints.Make_Not_Equals_Condition
        (Option_Instance => Self.Option_Ref,
         Value           => Value);
   end Not_Equals;

   ---------------------------------------------------------------------------
   --  Strongly-Typed Constraint Helpers
   ---------------------------------------------------------------------------

   function When_Value_Requires
     (Option_Instance : Argument_Access;
      Value           : T;
      Required_Args   : String_Type_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      --  Build the rule: if option = value, then required args must be present
      return Rule
        (Cond => Enum_Typed_Constraints.Make_Equals_Condition (Option_Instance, Value),
         Eff  => Must_Have (Required_Args));
   end When_Value_Requires;

   function When_Value_Forbids
     (Option_Instance : Argument_Access;
      Value           : T;
      Forbidden_Args  : String_Type_Array) return Typed_Rule
   is
      use Aclida.CLI.Validation.Typed_Rules;
      use Aclida.CLI.Validation.Concrete_Effects;
   begin
      --  Build the rule: if option = value, then forbidden args must NOT be present
      return Rule
        (Cond => Enum_Typed_Constraints.Make_Equals_Condition (Option_Instance, Value),
         Eff  => Must_Not_Have (Forbidden_Args));
   end When_Value_Forbids;

end Aclida.CLI.Types.Constrained.Enumerations;
