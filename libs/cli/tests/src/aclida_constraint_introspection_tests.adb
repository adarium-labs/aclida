-------------------------------------------------------------------------------
--  Aclida_Constraint_Introspection_Tests - Rule origin, members, Describe
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-003) @relation(FUNC-VAL-011) @relation(FUNC-VAL-014)

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Ada.Strings.Unbounded;

with String_Types; use String_Types;

with Aclida.Errors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Descriptions;
with Aclida.CLI.Validation.Typed_Relationships;
with Aclida.CLI.Validation.Typed_Rules;

package body Aclida_Constraint_Introspection_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Conds renames Aclida.CLI.Validation.Concrete_Conditions;
   package Effects renames Aclida.CLI.Validation.Concrete_Effects;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Rel renames Aclida.CLI.Validation.Typed_Relationships;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;

   use type Args.Nullable_Argument_Access;
   use type Cond_If.Rule_Op;
   use type Rules.Rule_Origin;

   function "+" (S : String) return String_Type renames To_String_Type;

   ---------------------------------------------------------------------------
   --  Typed entities
   ---------------------------------------------------------------------------

   type Age_Range is range 0 .. 150;
   package Age_Args is new Aclida.CLI.Types.Constrained.Integers (T => Age_Range);

   type Ratio is digits 6 range 0.0 .. 10.0;
   package Ratio_Args is new Aclida.CLI.Types.Constrained.Floats (T => Ratio);

   type Money is delta 0.01 range 0.0 .. 1000.0;
   for Money'Small use 0.01;
   package Money_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Money);

   type Byte is mod 256;
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   type Format is (Json, Yaml, Toml);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Format);

   package Text_Args is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  A condition that does not describe itself (keeps the null Describe)
   ---------------------------------------------------------------------------

   type Opaque_Condition is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Opaque_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is (True);

   overriding
   function To_String (Self : Opaque_Condition) return String_Type
   is (+"opaque");

   overriding
   function Get_Primary_Option_Name (Self : Opaque_Condition) return String_Type
   is (Empty_String);

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => +Long, Description => +"flag"));

   function Handle (F : Args.Flag_Access) return Args.Argument_Access
   is (Args.To_Argument_Access (F));

   procedure Give (F : Args.Flag_Access) is
   begin
      Args.Set_Flag_Value (F.all, True);
   end Give;

   function Is_Present (Argument_Ref : Args.Argument_Access) return Boolean
   is (Args.Is_Set (Argument_Ref));

   function Evaluate (R : Rules.Typed_Rule) return Aclida.CLI.Validation.Validation_Result
   is (Rules.Evaluate (R, Is_Present'Access));

   function Succeeds (R : Rules.Typed_Rule) return Boolean
   is (Aclida.CLI.Validation.Single_Results.Is_Success (Evaluate (R)));

   function Failure_Text (R : Rules.Typed_Rule) return String is
      Result : constant Aclida.CLI.Validation.Validation_Result := Evaluate (R);
   begin
      if Aclida.CLI.Validation.Single_Results.Is_Success (Result) then
         return "";
      end if;
      return To_UTF_8 (Aclida.Errors.Get_Message (Aclida.CLI.Validation.Single_Results.Get_Error (Result)));
   end Failure_Text;

   function Has_Text (Text : String; Part : String) return Boolean is
   begin
      for I in Text'First .. Text'Last - Part'Length + 1 loop
         if Text (I .. I + Part'Length - 1) = Part then
            return True;
         end if;
      end loop;
      return False;
   end Has_Text;

   procedure Assert_Members (R : Rules.Typed_Rule; Expected : Effects.Argument_Access_Array; Label : String) is
   begin
      Assert
        (Natural (Cond_If.Handle_Vectors.Length (R.Members)) = Expected'Length,
         Label & ": member count" & Cond_If.Handle_Vectors.Length (R.Members)'Image);
      for I in Expected'Range loop
         Assert
           (Cond_If.Handle_Vectors.Element (R.Members, I - Expected'First + 1)
            = Args.Nullable_Argument_Access (Expected (I)),
            Label & ": member" & I'Image);
      end loop;
   end Assert_Members;

   function Node (List : Cond_If.Rule_Node_List; Index : Positive) return Cond_If.Rule_Node
   is (Cond_If.Rule_Node_Vectors.Element (List, Index));

   function Count (List : Cond_If.Rule_Node_List) return Natural
   is (Natural (Cond_If.Rule_Node_Vectors.Length (List)));

   function Arg_Of (N : Cond_If.Rule_Node; Index : Positive := 1) return Args.Nullable_Argument_Access
   is (Cond_If.Handle_Vectors.Element (N.Args, Index));

   function Value_Of (N : Cond_If.Rule_Node; Index : Positive := 1) return String
   is (To_UTF_8 (Cond_If.Image_Vectors.Element (N.Values, Index)));

   function Child_Of (N : Cond_If.Rule_Node; Index : Positive) return Positive
   is (Cond_If.Index_Vectors.Element (N.Children, Index));

   --  The condition of R described: Present (Source) and <value leaf>, the
   --  leaf being returned.
   function Value_Leaf (R : Rules.Typed_Rule; Source : Args.Argument_Access; Label : String) return Cond_If.Rule_Node is
      List : Cond_If.Rule_Node_List;
      Root : Positive;
   begin
      Rules.Describe_Condition (R, List, Root);
      Assert (Count (List) = 3 and then Root = 3, Label & ": three nodes, root last");
      Assert (Node (List, 3).Op = Cond_If.Op_And, Label & ": root is and");
      Assert (Child_Of (Node (List, 3), 1) = 1 and then Child_Of (Node (List, 3), 2) = 2, Label & ": and (1, 2)");
      Assert (Node (List, 1).Op = Cond_If.Op_Present, Label & ": left is present");
      Assert (Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (Source), Label & ": present on the source");
      Assert (Arg_Of (Node (List, 2)) = Args.Nullable_Argument_Access (Source), Label & ": leaf on the source");
      Assert (R.Origin = Rules.Origin_Value_Driven, Label & ": origin value-driven");
      return Node (List, 2);
   end Value_Leaf;

   --  The effect of R described: one node Op over Target.
   procedure Assert_Effect (R : Rules.Typed_Rule; Op : Cond_If.Rule_Op; Target : Args.Argument_Access; Label : String)
   is
      List : Cond_If.Rule_Node_List;
      Root : Positive;
   begin
      Rules.Describe_Effect (R, List, Root);
      Assert (Count (List) = 1 and then Root = 1, Label & ": one effect node");
      Assert (Node (List, 1).Op = Op, Label & ": effect op " & Node (List, 1).Op'Image);
      Assert (Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (Target), Label & ": effect target");
   end Assert_Effect;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Introspection_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Introspection_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Introspection_Test);

   overriding
   function Name (T : Introspection_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constraint introspection: Exactly_One, Origin, Describe (ADR-0033)");
   end Name;

   ---------------------------------------------------------------------------
   --  Exactly_One (runtime fix)
   ---------------------------------------------------------------------------

   --  None present: the Must_Have_One message
   procedure Test_Exactly_One_None (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      A : constant Args.Flag_Access := Switch ("mode-a");
      B : constant Args.Flag_Access := Switch ("mode-b");
      R : constant Rules.Typed_Rule := Rel.Exactly_One ([Handle (A), Handle (B)]);
   begin
      Assert (not Succeeds (R), "none present fails");
      Assert
        (Has_Text (Failure_Text (R), "at least one of the options '--mode-a', '--mode-b' is required"),
         "none present: at-least-one message, got: " & Failure_Text (R));
   end Test_Exactly_One_None;

   --  Exactly one present: success, whichever it is
   procedure Test_Exactly_One_One (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      A : constant Args.Flag_Access := Switch ("mode-a");
      B : constant Args.Flag_Access := Switch ("mode-b");
      C : constant Args.Flag_Access := Switch ("mode-c");
      R : constant Rules.Typed_Rule := Rel.Exactly_One ([Handle (A), Handle (B), Handle (C)]);
   begin
      Give (C);
      Assert (Succeeds (R), "only --mode-c present succeeds: " & Failure_Text (R));
   end Test_Exactly_One_One;

   --  Two present: the only-one message
   procedure Test_Exactly_One_Two (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      A : constant Args.Flag_Access := Switch ("mode-a");
      B : constant Args.Flag_Access := Switch ("mode-b");
      R : constant Rules.Typed_Rule := Rel.Exactly_One ([Handle (A), Handle (B)]);
   begin
      Give (A);
      Give (B);
      Assert (not Succeeds (R), "two present fails");
      Assert
        (Has_Text (Failure_Text (R), "options '--mode-a', '--mode-b' cannot be used together"),
         "two present: only-one message, got: " & Failure_Text (R));
   end Test_Exactly_One_Two;

   --  Three arguments: two or three present fail, one succeeds
   procedure Test_Exactly_One_Three (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      A     : constant Args.Flag_Access := Switch ("mode-a");
      B     : constant Args.Flag_Access := Switch ("mode-b");
      C     : constant Args.Flag_Access := Switch ("mode-c");
      R     : constant Rules.Typed_Rule := Rel.Exactly_One ([Handle (A), Handle (B), Handle (C)]);
      Alone : constant Rules.Typed_Rule := Rel.Exactly_One ([Handle (A)]);
   begin
      Assert (not Succeeds (R), "none of three fails");
      Assert (not Succeeds (Alone), "a single absent candidate fails");
      Give (B);
      Assert (Succeeds (R), "one of three succeeds");
      Give (C);
      Assert
        (Has_Text (Failure_Text (R), "options '--mode-a', '--mode-b', '--mode-c' cannot be used together"),
         "two of three: only-one message, got: " & Failure_Text (R));
      Give (A);
      Assert (not Succeeds (R), "three of three fails");
      Assert (Succeeds (Alone), "a single present candidate succeeds");
   end Test_Exactly_One_Three;

   --  Degenerate lists of the other group helpers no longer raise
   procedure Test_Degenerate_Groups (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.3
      pragma Unreferenced (T);
      A : constant Args.Flag_Access := Switch ("solo");
   begin
      Give (A);
      Assert (Succeeds (Rel.Mutually_Exclusive ([1 => Handle (A)])), "a one-argument exclusion never fails");
      Assert (Succeeds (Rel.Co_Occurring ([1 .. 0 => Handle (A)])), "an empty co-occurrence never fails");
      Assert (Succeeds (Rel.Co_Occurring ([1 => Handle (A)])), "a one-argument co-occurrence holds");
   end Test_Degenerate_Groups;

   ---------------------------------------------------------------------------
   --  Origin and members
   ---------------------------------------------------------------------------

   procedure Test_Relationship_Origins (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_5_validation_callback_arg_ref.3
      pragma Unreferenced (T);
      A : constant Args.Argument_Access := Handle (Switch ("a"));
      B : constant Args.Argument_Access := Handle (Switch ("b"));
      C : constant Args.Argument_Access := Handle (Switch ("c"));

      procedure Check (R : Rules.Typed_Rule; Origin : Rules.Rule_Origin; Members : Effects.Argument_Access_Array) is
      begin
         Assert (R.Origin = Origin, Origin'Image & ": origin " & R.Origin'Image);
         Assert_Members (R, Members, Origin'Image);
      end Check;
   begin
      Check (Rel.Mutually_Exclusive ([A, B, C]), Rules.Origin_Mutually_Exclusive, [A, B, C]);
      Check (Rel.At_Least_One ([A, B]), Rules.Origin_At_Least_One, [A, B]);
      Check (Rel.Exactly_One ([C, A, B]), Rules.Origin_Exactly_One, [C, A, B]);
      Check (Rel.Co_Occurring ([B, C]), Rules.Origin_Co_Occurring, [B, C]);
      Check (Rel.Requires (A, B), Rules.Origin_Requires, [A, B]);
      Check (Rel.Requires (C, [A, B]), Rules.Origin_Requires, [C, A, B]);
      Check (Rel.Implies (B, A), Rules.Origin_Implies, [B, A]);
      Check (Rel.Conflicts (A, C), Rules.Origin_Conflicts, [A, C]);
      Check (Rules.Rule (Conds.Present (A), Effects.Fail), Rules.Origin_Custom, [1 .. 0 => A]);
      --  The customisation functions keep the origin
      Check (Rules.As_Warning (Rules.With_Id (Rel.Conflicts (A, C), +"no-ac")), Rules.Origin_Conflicts, [A, C]);
   end Test_Relationship_Origins;

   --  The relationship trees: Exactly_One is Always -> exactly-one, the
   --  exclusion an or of the pairs -> Fail
   procedure Test_Relationship_Trees (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: the Describe_Condition / Describe_Effect introspection trees are not governed by a test-verified
      --  LLR
      pragma Unreferenced (T);
      A    : constant Args.Argument_Access := Handle (Switch ("a"));
      B    : constant Args.Argument_Access := Handle (Switch ("b"));
      C    : constant Args.Argument_Access := Handle (Switch ("c"));
      List : Cond_If.Rule_Node_List;
      Root : Positive;
   begin
      Rules.Describe_Condition (Rel.Exactly_One ([A, B, C]), List, Root);
      Assert (Count (List) = 1 and then Node (List, Root).Op = Cond_If.Op_Always, "exactly-one: always");
      List.Clear;
      Rules.Describe_Effect (Rel.Exactly_One ([A, B, C]), List, Root);
      Assert (Node (List, Root).Op = Cond_If.Op_Exactly_One, "exactly-one effect");
      Assert (Natural (Cond_If.Handle_Vectors.Length (Node (List, Root).Args)) = 3, "exactly-one: three args");
      Assert (Arg_Of (Node (List, Root), 3) = Args.Nullable_Argument_Access (C), "exactly-one: third is c");

      --  (a and b) or (a and c) or (b and c)
      List.Clear;
      Rules.Describe_Condition (Rel.Mutually_Exclusive ([A, B, C]), List, Root);
      Assert (Count (List) = 11 and then Root = 11, "exclusion: 9 leaves/ands and 2 ors");
      Assert (Node (List, Root).Op = Cond_If.Op_Or, "exclusion: root or");
      Assert (Node (List, 3).Op = Cond_If.Op_And, "exclusion: first pair");
      Assert
        (Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (A)
         and then Arg_Of (Node (List, 2)) = Args.Nullable_Argument_Access (B),
         "exclusion: first pair is (a, b)");
      List.Clear;
      Rules.Describe_Effect (Rel.Mutually_Exclusive ([A, B]), List, Root);
      Assert (Node (List, Root).Op = Cond_If.Op_Fail, "exclusion: fail");
      Assert (Length (Node (List, Root).Message) = 0, "exclusion: no custom message");
   end Test_Relationship_Trees;

   ---------------------------------------------------------------------------
   --  Value-driven helpers of each generic
   ---------------------------------------------------------------------------

   procedure Test_Integer_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      Age     : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => +"age");
      Consent : constant Args.Argument_Access := Handle (Switch ("consent"));
      R       : constant Rules.Typed_Rule := Age_Args.When_Less_Than_Requires (Age, 18, [Consent]);
      Leaf    : constant Cond_If.Rule_Node := Value_Leaf (R, Age, "integer");
   begin
      Assert (Leaf.Op = Cond_If.Op_Lt and then Value_Of (Leaf) = "18", "integer: lt 18");
      Assert_Effect (R, Cond_If.Op_Must_Have, Consent, "integer");
      Assert_Members (R, [Age, Consent], "integer");
   end Test_Integer_Helper;

   procedure Test_Float_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      Ratio_O : constant Args.Argument_Access := Ratio_Args.Create_Option (Long_Name => +"ratio");
      Fast    : constant Args.Argument_Access := Handle (Switch ("fast"));
      R       : constant Rules.Typed_Rule := Ratio_Args.When_In_Range_Forbids (Ratio_O, 0.5, 1.5, [Fast]);
      Leaf    : constant Cond_If.Rule_Node := Value_Leaf (R, Ratio_O, "float");
   begin
      Assert (Leaf.Op = Cond_If.Op_In_Range, "float: in range");
      Assert
        (Value_Of (Leaf, 1) = "0.5" and then Value_Of (Leaf, 2) = "1.5", "float: 0.5 .. 1.5, got " & Value_Of (Leaf));
      Assert_Effect (R, Cond_If.Op_Must_Not_Have, Fast, "float");
   end Test_Float_Helper;

   procedure Test_Fixed_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      Price : constant Args.Argument_Access := Money_Args.Create_Option (Long_Name => +"price");
      Audit : constant Args.Argument_Access := Handle (Switch ("audit"));
      R     : constant Rules.Typed_Rule := Money_Args.When_Greater_Than_Requires (Price, 99.5, [Audit]);
      Leaf  : constant Cond_If.Rule_Node := Value_Leaf (R, Price, "fixed");
   begin
      Assert (Leaf.Op = Cond_If.Op_Gt and then Value_Of (Leaf) = "99.5", "fixed: gt 99.5, got " & Value_Of (Leaf));
      Assert_Effect (R, Cond_If.Op_Must_Have, Audit, "fixed");
   end Test_Fixed_Helper;

   procedure Test_Modular_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      Level : constant Args.Argument_Access := Byte_Args.Create_Option (Long_Name => +"level");
      Safe  : constant Args.Argument_Access := Handle (Switch ("safe"));
      R     : constant Rules.Typed_Rule := Byte_Args.When_Greater_Than_Forbids (Level, 200, [Safe]);
      Leaf  : constant Cond_If.Rule_Node := Value_Leaf (R, Level, "modular");
   begin
      Assert (Leaf.Op = Cond_If.Op_Gt and then Value_Of (Leaf) = "200", "modular: gt 200");
      Assert_Effect (R, Cond_If.Op_Must_Not_Have, Safe, "modular");
   end Test_Modular_Helper;

   procedure Test_Enumeration_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13
      pragma Unreferenced (T);
      Fmt    : constant Args.Argument_Access := Format_Args.Create_Option (Long_Name => +"format");
      Schema : constant Args.Argument_Access := Handle (Switch ("schema"));
      R      : constant Rules.Typed_Rule := Format_Args.When_Value_Requires (Fmt, Yaml, [Schema]);
      List   : Cond_If.Rule_Node_List;
      Root   : Positive;
   begin
      --  The enumeration helper has no presence node: the condition is the
      --  comparison itself.
      Rules.Describe_Condition (R, List, Root);
      Assert (Count (List) = 1 and then Root = 1, "enumeration: one node");
      Assert (Node (List, 1).Op = Cond_If.Op_Eq, "enumeration: eq");
      Assert (Value_Of (Node (List, 1)) = "yaml", "enumeration: the input spelling, got " & Value_Of (Node (List, 1)));
      Assert (Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (Fmt), "enumeration: on --format");
      Assert (R.Origin = Rules.Origin_Value_Driven, "enumeration: value-driven");
      Assert_Members (R, [Fmt, Schema], "enumeration");
      Assert_Effect (R, Cond_If.Op_Must_Have, Schema, "enumeration");
   end Test_Enumeration_Helper;

   procedure Test_String_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9
      pragma Unreferenced (T);
      Name  : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => +"name");
      Extra : constant Args.Argument_Access := Handle (Switch ("extra"));
      Picks : Text_Args.Value_Vector;
      Leaf  : Cond_If.Rule_Node;
   begin
      Text_Args.Value_Vectors.Append (Picks, +"a");
      Text_Args.Value_Vectors.Append (Picks, +"b");

      Leaf := Value_Leaf (Text_Args.When_One_Of_Requires (Name, Picks, [Extra]), Name, "one-of");
      Assert
        (Leaf.Op = Cond_If.Op_One_Of
         and then Natural (Cond_If.Image_Vectors.Length (Leaf.Values)) = 2
         and then Value_Of (Leaf, 1) = "a"
         and then Value_Of (Leaf, 2) = "b",
         "one-of a, b");

      Leaf := Value_Leaf (Text_Args.When_Length_In_Range_Forbids (Name, 2, 5, [Extra]), Name, "length range");
      Assert
        (Leaf.Op = Cond_If.Op_Length_In_Range and then Value_Of (Leaf, 1) = "2" and then Value_Of (Leaf, 2) = "5",
         "length in 2 .. 5");

      Leaf := Value_Leaf (Text_Args.When_Length_Less_Than_Requires (Name, 3, [Extra]), Name, "length lt");
      Assert
        (Leaf.Op = Cond_If.Op_Length_Lt
         and then Natural (Cond_If.Image_Vectors.Length (Leaf.Values)) = 1
         and then Value_Of (Leaf) = "3",
         "length < 3");

      Leaf := Value_Leaf (Text_Args.When_Not_Value_Forbids (Name, +"root", [Extra]), Name, "ne");
      Assert (Leaf.Op = Cond_If.Op_Ne and then Value_Of (Leaf) = "root", "ne root");

      Leaf := Value_Leaf (Text_Args.When_Starts_With_Requires (Name, +"x-", [Extra]), Name, "starts");
      Assert (Leaf.Op = Cond_If.Op_Starts_With and then Value_Of (Leaf) = "x-", "starts with x-");

      Leaf := Value_Leaf (Text_Args.When_Contains_Forbids (Name, +"..", [Extra]), Name, "contains");
      Assert (Leaf.Op = Cond_If.Op_Contains and then Value_Of (Leaf) = "..", "contains ..");

      Assert_Effect
        (Text_Args.When_Ends_With_Forbids (Name, +".tmp", [Extra]), Cond_If.Op_Must_Not_Have, Extra, "ends");
   end Test_String_Helpers;

   ---------------------------------------------------------------------------
   --  Composed generic rules
   ---------------------------------------------------------------------------

   procedure Test_Composed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.14 llr_9_val.15
      pragma Unreferenced (T);
      use Conds;
      use Effects;
      A    : constant Args.Argument_Access := Handle (Switch ("a"));
      B    : constant Args.Argument_Access := Handle (Switch ("b"));
      X    : constant Args.Argument_Access := Handle (Switch ("x"));
      Y    : constant Args.Argument_Access := Handle (Switch ("y"));
      R    : constant Rules.Typed_Rule :=
        Rules.Rule
          (Cond => (Present (A) or not Absent (B)) and Always,
           Eff  => Must_Have ([X]) and (Must_Not_Have ([Y]) or Fail_With_Message (+"boom")));
      List : Cond_If.Rule_Node_List;
      Root : Positive;
   begin
      Assert (R.Origin = Rules.Origin_Custom, "custom origin");

      --  1 present(a), 2 absent(b), 3 not(2), 4 or(1, 3), 5 always, 6 and(4, 5)
      Rules.Describe_Condition (R, List, Root);
      Assert (Count (List) = 6 and then Root = 6, "condition: six nodes");
      Assert
        (Node (List, 1).Op = Cond_If.Op_Present and then Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (A),
         "1 present a");
      Assert
        (Node (List, 2).Op = Cond_If.Op_Absent and then Arg_Of (Node (List, 2)) = Args.Nullable_Argument_Access (B),
         "2 absent b");
      Assert (Node (List, 3).Op = Cond_If.Op_Not and then Child_Of (Node (List, 3), 1) = 2, "3 not (2)");
      Assert (Natural (Cond_If.Index_Vectors.Length (Node (List, 3).Children)) = 1, "not has one child");
      Assert
        (Node (List, 4).Op = Cond_If.Op_Or
         and then Child_Of (Node (List, 4), 1) = 1
         and then Child_Of (Node (List, 4), 2) = 3,
         "4 or (1, 3)");
      Assert (Node (List, 5).Op = Cond_If.Op_Always, "5 always");
      Assert
        (Node (List, 6).Op = Cond_If.Op_And
         and then Child_Of (Node (List, 6), 1) = 4
         and then Child_Of (Node (List, 6), 2) = 5,
         "6 and (4, 5)");

      --  Effect in its own list: 1 must-have x, 2 must-not-have y,
      --  3 fail "boom", 4 or (2, 3), 5 and (1, 4)
      List.Clear;
      Rules.Describe_Effect (R, List, Root);
      Assert (Count (List) = 5 and then Root = 5, "effect: five nodes");
      Assert
        (Node (List, 1).Op = Cond_If.Op_Must_Have and then Arg_Of (Node (List, 1)) = Args.Nullable_Argument_Access (X),
         "1 must-have x");
      Assert
        (Node (List, 2).Op = Cond_If.Op_Must_Not_Have
         and then Arg_Of (Node (List, 2)) = Args.Nullable_Argument_Access (Y),
         "2 must-not-have y");
      Assert (Node (List, 3).Op = Cond_If.Op_Fail and then To_UTF_8 (Node (List, 3).Message) = "boom", "3 fail boom");
      Assert (Node (List, 4).Op = Cond_If.Op_Or and then Child_Of (Node (List, 4), 2) = 3, "4 or (2, 3)");
      Assert (Node (List, 5).Op = Cond_If.Op_And and then Child_Of (Node (List, 5), 1) = 1, "5 and (1, 4)");

      --  Describing appends: the condition after the effect starts at 6
      Rules.Describe_Condition (R, List, Root);
      Assert (Root = 11 and then Node (List, 11).Op = Cond_If.Op_And, "appended tree: root 11");
      Assert (Child_Of (Node (List, 11), 1) = 9, "appended tree: indices are absolute");
   end Test_Composed_Rule;

   --  Typed and string conditions inside a composed rule; an opaque
   --  condition is Op_Unknown; Must_Have_One and Never
   procedure Test_Composed_Typed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.14 llr_9_val.15 llr_10_constrained_strings.8
      pragma Unreferenced (T);
      Age    : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => +"age");
      Name   : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => +"name");
      X      : constant Args.Argument_Access := Handle (Switch ("x"));
      Y      : constant Args.Argument_Access := Handle (Switch ("y"));
      Opaque : constant Cond_If.Condition_Interface_Ref := new Opaque_Condition;
      R      : constant Rules.Typed_Rule :=
        Rules.Rule
          (Cond =>
             Conds.Make_And_Condition
               (Conds.Make_Or_Condition
                  (Age_Args.Constraints (Age).In_Range (1, 9), Text_Args.Constraints (Name).Only_Characters (+"abc")),
                Conds.Make_And_Condition (Text_Args.Constraints (Name).Without_Characters (+"!"), Opaque)),
           Eff  => Effects.Must_Have_One ([X, Y]));
      List   : Cond_If.Rule_Node_List;
      Root   : Positive;
   begin
      --  1 in-range, 2 only-chars, 3 or, 4 without-chars, 5 unknown, 6 and, 7 and
      Rules.Describe_Condition (R, List, Root);
      Assert (Count (List) = 7 and then Root = 7, "seven nodes");
      Assert
        (Node (List, 1).Op = Cond_If.Op_In_Range
         and then Value_Of (Node (List, 1), 1) = "1"
         and then Value_Of (Node (List, 1), 2) = "9",
         "in range 1 .. 9");
      Assert (Node (List, 2).Op = Cond_If.Op_Only_Chars and then Value_Of (Node (List, 2)) = "abc", "only abc");
      Assert (Node (List, 4).Op = Cond_If.Op_Without_Chars and then Value_Of (Node (List, 4)) = "!", "without !");
      Assert (Node (List, 5).Op = Cond_If.Op_Unknown, "opaque condition: unknown");
      Assert (Natural (Cond_If.Handle_Vectors.Length (Node (List, 5).Args)) = 0, "unknown: no argument");
      Assert (Child_Of (Node (List, 6), 2) = 5 and then Child_Of (Node (List, 7), 2) = 6, "and nesting");

      List.Clear;
      Rules.Describe_Effect (R, List, Root);
      Assert
        (Node (List, Root).Op = Cond_If.Op_Must_Have_One
         and then Natural (Cond_If.Handle_Vectors.Length (Node (List, Root).Args)) = 2,
         "must-have-one of two");

      List.Clear;
      Rules.Describe_Condition (Rules.Rule (Conds.Never, Effects.Fail), List, Root);
      Assert (Node (List, Root).Op = Cond_If.Op_Never, "never");
      List.Clear;
      Rules.Describe_Condition (Rules.Rule (null, Effects.Fail), List, Root);
      Assert (Node (List, Root).Op = Cond_If.Op_Never, "a null condition never applies");
   end Test_Composed_Typed_Rule;

   ---------------------------------------------------------------------------
   --  Closed descriptions (P7e-1b): a trace of the generic walk
   ---------------------------------------------------------------------------

   package Dsc renames Aclida.CLI.Validation.Descriptions;

   Trace : Ada.Strings.Unbounded.Unbounded_String;

   function Digit (N : Natural) return String is (String'(1 => Character'Val (Character'Pos ('0') + N)));

   procedure Emit (Text : String) is
   begin
      Ada.Strings.Unbounded.Append (Trace, Text);
   end Emit;

   procedure T_Constant (Op : Dsc.Rule_Op; Depth : Natural) is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth));
   end T_Constant;

   procedure T_Argument (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Depth : Natural) is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(" & To_UTF_8 (Args.Get_Long_Name (Arg)) & ")");
   end T_Argument;

   procedure T_Compared (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Value : String_Type; Depth : Natural) is
   begin
      Emit
        (Dsc.Rule_Op'Image (Op)
         & "@"
         & Digit (Depth)
         & "("
         & To_UTF_8 (Args.Get_Long_Name (Arg))
         & ","
         & To_UTF_8 (Value)
         & ")");
   end T_Compared;

   procedure T_Bounded
     (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Minimum, Maximum : String_Type; Depth : Natural) is
   begin
      Emit
        (Dsc.Rule_Op'Image (Op)
         & "@"
         & Digit (Depth)
         & "("
         & To_UTF_8 (Args.Get_Long_Name (Arg))
         & ","
         & To_UTF_8 (Minimum)
         & ","
         & To_UTF_8 (Maximum)
         & ")");
   end T_Bounded;

   procedure T_Listed (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Values : Dsc.Value_Vectors.Vector; Depth : Natural)
   is
   begin
      Emit
        (Dsc.Rule_Op'Image (Op)
         & "@"
         & Digit (Depth)
         & "("
         & To_UTF_8 (Args.Get_Long_Name (Arg))
         & ","
         & Digit (Natural (Dsc.Value_Vectors.Length (Values)))
         & ")");
   end T_Listed;

   procedure T_Handles (Op : Dsc.Rule_Op; Handles : Dsc.Handle_Vectors.Vector; Depth : Natural) is
   begin
      Emit
        (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(" & Digit (Natural (Dsc.Handle_Vectors.Length (Handles)))
         & ")");
   end T_Handles;

   procedure T_Fail (Message : String_Type; Depth : Natural) is
   begin
      Emit ("OP_FAIL@" & Digit (Depth) & "(" & To_UTF_8 (Message) & ")");
   end T_Fail;

   procedure T_Enter (Op : Dsc.Rule_Op; Depth : Natural) is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "[");
   end T_Enter;

   procedure T_Enter_Child (Depth : Natural) is
      pragma Unreferenced (Depth);
   begin
      Emit ("(");
   end T_Enter_Child;

   procedure T_Leave_Child (Depth : Natural) is
      pragma Unreferenced (Depth);
   begin
      Emit (")");
   end T_Leave_Child;

   procedure T_Leave (Op : Dsc.Rule_Op; Depth : Natural) is
      pragma Unreferenced (Op, Depth);
   begin
      Emit ("]");
   end T_Leave;

   procedure Trace_Walk is new
     Dsc.Walk
       (On_Constant     => T_Constant,
        On_Argument     => T_Argument,
        On_Compared     => T_Compared,
        On_Bounded      => T_Bounded,
        On_Listed       => T_Listed,
        On_Handles      => T_Handles,
        On_Fail         => T_Fail,
        Enter_Composite => T_Enter,
        Enter_Child     => T_Enter_Child,
        Leave_Child     => T_Leave_Child,
        Leave_Composite => T_Leave);

   function Traced (Item : Dsc.Description) return String is
   begin
      Ada.Strings.Unbounded.Set_Unbounded_String (Trace, "");
      Trace_Walk (Item, 0);
      return Ada.Strings.Unbounded.To_String (Trace);
   end Traced;

   Target : Args.Argument_Access := Handle (Switch ("target"));

   function Is_Target (Arg : Args.Argument_Access) return Boolean
   is (Arg = Target);

   function Mentions_Target is new Dsc.Some_Handle (Is_Target);

   --  One leaf per operation, and the empty and messaged forms of fail.
   procedure Test_Description_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A      : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B      : constant Args.Argument_Access := Handle (Switch ("beta"));
      NA     : constant String := To_UTF_8 (Args.Get_Long_Name (A));
      Pair   : Dsc.Handle_Vectors.Vector;
      Values : Dsc.Value_Vectors.Vector;
   begin
      Dsc.Handle_Vectors.Append (Pair, A);
      Dsc.Handle_Vectors.Append (Pair, B);
      Dsc.Value_Vectors.Append (Values, +"x");
      Dsc.Value_Vectors.Append (Values, +"y");

      Assert (Traced (Dsc.Unknown) = "OP_UNKNOWN@0", "unknown is one unknown leaf");
      Assert (Traced (Dsc.Always) = "OP_ALWAYS@0", "always");
      Assert (Traced (Dsc.Never) = "OP_NEVER@0", "never");
      Assert (Traced (Dsc.Present (A)) = "OP_PRESENT@0(" & NA & ")", "present");
      Assert (Traced (Dsc.Absent (A)) = "OP_ABSENT@0(" & NA & ")", "absent");
      Assert (Traced (Dsc.Equal (A, Empty_String)) = "OP_EQ@0(" & NA & ",)", "an empty compared value is kept");
      Assert (Traced (Dsc.Length_Less (A, +"3")) = "OP_LENGTH_LT@0(" & NA & ",3)", "length less");
      Assert (Traced (Dsc.In_Range (A, +"1", +"9")) = "OP_IN_RANGE@0(" & NA & ",1,9)", "in range");
      Assert
        (Traced (Dsc.Length_In_Range (A, +"2", +"5")) = "OP_LENGTH_IN_RANGE@0(" & NA & ",2,5)",
         "length in range");
      Assert (Traced (Dsc.One_Of (A, Values)) = "OP_ONE_OF@0(" & NA & ",2)", "one of two values");
      Assert (Traced (Dsc.Must_Have (Pair)) = "OP_MUST_HAVE@0(2)", "must have two handles");
      Assert (Traced (Dsc.Exactly_One (Pair)) = "OP_EXACTLY_ONE@0(2)", "exactly one of two");
      Assert (Traced (Dsc.Fail (Empty_String)) = "OP_FAIL@0()", "fail without a message");
      Assert (Traced (Dsc.Fail (+"boom")) = "OP_FAIL@0(boom)", "fail with a message");
      Assert
        (Traced (Dsc.Negate (Dsc.Unknown)) = "OP_NOT@0[(OP_UNKNOWN@1)]",
         "negating unknown: the unknown operand is materialised");
   end Test_Description_Shapes;

   --  Composition is a value: operands are copied, the tree is read back in
   --  left-to-right order, a reused operand appears twice, and an operand
   --  that is itself a composite keeps its own shape.
   procedure Test_Description_Composition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A     : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B     : constant Args.Argument_Access := Handle (Switch ("beta"));
      NA    : constant String := To_UTF_8 (Args.Get_Long_Name (A));
      NB    : constant String := To_UTF_8 (Args.Get_Long_Name (B));
      Empty : Dsc.Description;
      Sub   : constant Dsc.Description := Dsc.Present (A);
   begin
      Assert
        (Traced (Dsc.Conjoin (Dsc.Present (A), Dsc.Negate (Dsc.Absent (B))))
         = "OP_AND@0[(OP_PRESENT@1(" & NA & "))(OP_NOT@1[(OP_ABSENT@2(" & NB & "))])]",
         "conjoin of a presence and a negated absence");
      Assert
        (Traced (Dsc.Disjoin (Dsc.Unknown, Dsc.Present (A))) = "OP_OR@0[(OP_UNKNOWN@1)(OP_PRESENT@1(" & NA & "))]",
         "an unknown operand is one leaf");
      Assert
        (Traced (Dsc.Conjoin (Sub, Sub)) = "OP_AND@0[(OP_PRESENT@1(" & NA & "))(OP_PRESENT@1(" & NA & "))]",
         "a reused operand appears at both places");
      Assert
        (Traced (Dsc.Disjoin (Dsc.Conjoin (Dsc.Present (A), Dsc.Present (B)), Dsc.Absent (A)))
         = "OP_OR@0[(OP_AND@1[(OP_PRESENT@2(" & NA & "))(OP_PRESENT@2(" & NB & "))])(OP_ABSENT@1(" & NA & "))]",
         "a deep left operand: the left distance crosses the whole right operand");
      Assert (Traced (Empty) = "OP_UNKNOWN@0", "a description never assigned reads as unknown");
      Assert
        (Traced (Dsc.Conjoin (Empty, Dsc.Present (A))) = "OP_AND@0[(OP_UNKNOWN@1)(OP_PRESENT@1(" & NA & "))]",
         "an unassigned operand composes as unknown");
   end Test_Description_Composition;

   --  The handle predicate: found in a descendant, never in a constant.
   procedure Test_Description_Handles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A     : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B     : constant Args.Argument_Access := Handle (Switch ("beta"));
      C     : constant Args.Argument_Access := Handle (Switch ("gamma"));
      Tree  : constant Dsc.Description :=
        Dsc.Conjoin (Dsc.Present (A), Dsc.Negate (Dsc.Absent (B)));
   begin
      Target := B;
      Assert (Mentions_Target (Tree), "a handle of a descendant is found");
      Target := C;
      Assert (not Mentions_Target (Tree), "an absent handle is not found");
      Target := A;
      Assert (Mentions_Target (Dsc.Conjoin (Dsc.Present (A), Dsc.Unknown)), "the first handle is found");
      Assert (not Mentions_Target (Dsc.Unknown), "unknown mentions no handle");
   end Test_Description_Handles;

   overriding
   procedure Register_Tests (T : in out Introspection_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Description_Shapes'Access, "Descriptions: one shape per operation");
      Register_Routine (T, Test_Description_Composition'Access, "Descriptions: composition and default");
      Register_Routine (T, Test_Description_Handles'Access, "Descriptions: handle predicate");
      Register_Routine (T, Test_Exactly_One_None'Access, "Exactly_One: none present");
      Register_Routine (T, Test_Exactly_One_One'Access, "Exactly_One: one present");
      Register_Routine (T, Test_Exactly_One_Two'Access, "Exactly_One: two present");
      Register_Routine (T, Test_Exactly_One_Three'Access, "Exactly_One: three arguments, one argument");
      Register_Routine (T, Test_Degenerate_Groups'Access, "Group helpers with fewer than two arguments");
      Register_Routine (T, Test_Relationship_Origins'Access, "Origin and members of each relationship helper");
      Register_Routine (T, Test_Relationship_Trees'Access, "Describe: Exactly_One and Mutually_Exclusive");
      Register_Routine (T, Test_Integer_Helper'Access, "Describe: integer When_Less_Than_Requires");
      Register_Routine (T, Test_Float_Helper'Access, "Describe: float When_In_Range_Forbids");
      Register_Routine (T, Test_Fixed_Helper'Access, "Describe: fixed When_Greater_Than_Requires");
      Register_Routine (T, Test_Modular_Helper'Access, "Describe: modular When_Greater_Than_Forbids");
      Register_Routine (T, Test_Enumeration_Helper'Access, "Describe: enumeration When_Value_Requires");
      Register_Routine (T, Test_String_Helpers'Access, "Describe: string When_* helpers");
      Register_Routine (T, Test_Composed_Rule'Access, "Describe: composed generic rule");
      Register_Routine (T, Test_Composed_Typed_Rule'Access, "Describe: typed, string and opaque conditions");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Introspection_Test));
      return Result;
   end Suite;

end Aclida_Constraint_Introspection_Tests;
