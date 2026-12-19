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

with Aclida_UTF8_Test_Text;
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
with Aclida.UTF_8;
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
   use type Rules.Rule_Origin;

   function "+" (S : String) return String_Type renames To_String_Type;
   function "+" (S : String) return String renames Aclida_UTF8_Test_Text.To_String_Type;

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
   function To_String (Self : Opaque_Condition) return Aclida.UTF_8.UTF_8_String
   is ("opaque");

   overriding
   function Get_Primary_Option_Name (Self : Opaque_Condition) return Aclida.UTF_8.UTF_8_String
   is ("");

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Switch (Long : String) return Args.Flag_Access
   is (Args.New_Flag (Long_Name => Long, Description => "flag"));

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
      return Aclida.Errors.Get_Message (Aclida.CLI.Validation.Single_Results.Get_Error (Result));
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

   ---------------------------------------------------------------------------
   --  Closed descriptions (P7e-1b): a trace of the generic walk
   ---------------------------------------------------------------------------

   package Dsc renames Aclida.CLI.Validation.Descriptions;

   Trace : Ada.Strings.Unbounded.Unbounded_String;

   function Digit (N : Natural) return String
   is (String'(1 => Character'Val (Character'Pos ('0') + N)));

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
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(" & Args.Get_Long_Name (Arg) & ")");
   end T_Argument;

   procedure T_Compared
     (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Value : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(" & Args.Get_Long_Name (Arg) & "," & Value & ")");
   end T_Compared;

   procedure T_Bounded
     (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Minimum, Maximum : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
   begin
      Emit
        (Dsc.Rule_Op'Image (Op)
         & "@"
         & Digit (Depth)
         & "("
         & Args.Get_Long_Name (Arg)
         & ","
         & Minimum
         & ","
         & Maximum
         & ")");
   end T_Bounded;

   procedure T_Listed (Op : Dsc.Rule_Op; Arg : Args.Argument_Access; Values : Dsc.Value_Vectors.Vector; Depth : Natural)
   is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(" & Args.Get_Long_Name (Arg) & ",");
      for I in 1 .. Natural (Dsc.Value_Vectors.Length (Values)) loop
         if I > 1 then
            Emit ("|");
         end if;
         Emit (Dsc.Value_Vectors.Element (Values, I));
      end loop;
      Emit (")");
   end T_Listed;

   procedure T_Handles (Op : Dsc.Rule_Op; Handles : Dsc.Handle_Vectors.Vector; Depth : Natural) is
   begin
      Emit (Dsc.Rule_Op'Image (Op) & "@" & Digit (Depth) & "(");
      for I in 1 .. Natural (Dsc.Handle_Vectors.Length (Handles)) loop
         if I > 1 then
            Emit (",");
         end if;
         Emit (Args.Get_Long_Name (Dsc.Handle_Vectors.Element (Handles, I)));
      end loop;
      Emit (")");
   end T_Handles;

   procedure T_Fail (Message : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
   begin
      Emit ("OP_FAIL@" & Digit (Depth) & "(" & Message & ")");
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

   function Name_Of (Arg : Args.Argument_Access) return String
   is (Args.Get_Long_Name (Arg));

   function Cond_Trace (R : Rules.Typed_Rule) return String
   is (Traced (Rules.Describe_Condition (R)));

   function Effect_Trace (R : Rules.Typed_Rule) return String
   is (Traced (Rules.Describe_Effect (R)));

   --  The condition of a value rule: and (present (Source), Leaf), the leaf at depth 1.
   function Value_Trace (Source : Args.Argument_Access; Leaf : String) return String
   is ("OP_AND@0[(OP_PRESENT@1(" & Name_Of (Source) & "))(" & Leaf & ")]");

   procedure Check_Value (R : Rules.Typed_Rule; Source : Args.Argument_Access; Leaf : String; Label : String) is
   begin
      Assert (R.Origin = Rules.Origin_Value_Driven, Label & ": origin value-driven");
      Assert (Cond_Trace (R) = Value_Trace (Source, Leaf), Label & ": condition " & Cond_Trace (R));
   end Check_Value;

   procedure Assert_Effect (R : Rules.Typed_Rule; Op : String; Target : Args.Argument_Access; Label : String) is
   begin
      Assert (Effect_Trace (R) = Op & "@0(" & Name_Of (Target) & ")", Label & ": effect " & Effect_Trace (R));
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
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A  : constant Args.Argument_Access := Handle (Switch ("a"));
      B  : constant Args.Argument_Access := Handle (Switch ("b"));
      C  : constant Args.Argument_Access := Handle (Switch ("c"));
      NA : constant String := Name_Of (A);
      NB : constant String := Name_Of (B);
      NC : constant String := Name_Of (C);
   begin
      Assert (Cond_Trace (Rel.Exactly_One ([A, B, C])) = "OP_ALWAYS@0", "exactly-one: always");
      Assert
        (Effect_Trace (Rel.Exactly_One ([A, B, C])) = "OP_EXACTLY_ONE@0(" & NA & "," & NB & "," & NC & ")",
         "exactly-one effect: the three arguments in order");

      --  (a and b) or (a and c) or (b and c), the pairs left to right
      Assert
        (Cond_Trace (Rel.Mutually_Exclusive ([A, B, C]))
         = "OP_OR@0[(OP_OR@1[(OP_AND@2[(OP_PRESENT@3("
           & NA
           & "))(OP_PRESENT@3("
           & NB
           & "))])"
           & "(OP_AND@2[(OP_PRESENT@3("
           & NA
           & "))(OP_PRESENT@3("
           & NC
           & "))])])"
           & "(OP_AND@1[(OP_PRESENT@2("
           & NB
           & "))(OP_PRESENT@2("
           & NC
           & "))])]",
         "exclusion: pairwise or of the pairs");
      Assert
        (Effect_Trace (Rel.Mutually_Exclusive ([A, B])) = "OP_FAIL@0()", "exclusion: fail without a custom message");
   end Test_Relationship_Trees;

   ---------------------------------------------------------------------------
   --  Value-driven helpers of each generic
   ---------------------------------------------------------------------------

   procedure Test_Integer_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.36
      pragma Unreferenced (T);
      Age     : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age");
      Consent : constant Args.Argument_Access := Handle (Switch ("consent"));
      R       : constant Rules.Typed_Rule := Age_Args.When_Less_Than_Requires (Age, 18, [Consent]);
   begin
      Check_Value (R, Age, "OP_LT@1(" & Name_Of (Age) & ",18)", "integer");
      Assert_Effect (R, "OP_MUST_HAVE", Consent, "integer");
      Assert_Members (R, [Age, Consent], "integer");
   end Test_Integer_Helper;

   procedure Test_Float_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.36
      pragma Unreferenced (T);
      Ratio_O : constant Args.Argument_Access := Ratio_Args.Create_Option (Long_Name => "ratio");
      Fast    : constant Args.Argument_Access := Handle (Switch ("fast"));
      R       : constant Rules.Typed_Rule := Ratio_Args.When_In_Range_Forbids (Ratio_O, 0.5, 1.5, [Fast]);
   begin
      Check_Value (R, Ratio_O, "OP_IN_RANGE@1(" & Name_Of (Ratio_O) & ",0.5,1.5)", "float");
      Assert_Effect (R, "OP_MUST_NOT_HAVE", Fast, "float");
   end Test_Float_Helper;

   procedure Test_Fixed_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.36
      pragma Unreferenced (T);
      Price : constant Args.Argument_Access := Money_Args.Create_Option (Long_Name => "price");
      Audit : constant Args.Argument_Access := Handle (Switch ("audit"));
      R     : constant Rules.Typed_Rule := Money_Args.When_Greater_Than_Requires (Price, 99.5, [Audit]);
   begin
      Check_Value (R, Price, "OP_GT@1(" & Name_Of (Price) & ",99.5)", "fixed");
      Assert_Effect (R, "OP_MUST_HAVE", Audit, "fixed");
   end Test_Fixed_Helper;

   procedure Test_Modular_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.36
      pragma Unreferenced (T);
      Level : constant Args.Argument_Access := Byte_Args.Create_Option (Long_Name => "level");
      Safe  : constant Args.Argument_Access := Handle (Switch ("safe"));
      R     : constant Rules.Typed_Rule := Byte_Args.When_Greater_Than_Forbids (Level, 200, [Safe]);
   begin
      Check_Value (R, Level, "OP_GT@1(" & Name_Of (Level) & ",200)", "modular");
      Assert_Effect (R, "OP_MUST_NOT_HAVE", Safe, "modular");
   end Test_Modular_Helper;

   procedure Test_Enumeration_Helper (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.36
      pragma Unreferenced (T);
      Fmt    : constant Args.Argument_Access := Format_Args.Create_Option (Long_Name => "format");
      Schema : constant Args.Argument_Access := Handle (Switch ("schema"));
      R      : constant Rules.Typed_Rule := Format_Args.When_Value_Requires (Fmt, Yaml, [Schema]);
   begin
      --  The enumeration helper has no presence node: the condition is the
      --  comparison itself, with the input spelling of the value.
      Assert (R.Origin = Rules.Origin_Value_Driven, "enumeration: value-driven");
      Assert (Cond_Trace (R) = "OP_EQ@0(" & Name_Of (Fmt) & ",yaml)", "enumeration: eq yaml, got " & Cond_Trace (R));
      Assert_Members (R, [Fmt, Schema], "enumeration");
      Assert_Effect (R, "OP_MUST_HAVE", Schema, "enumeration");
   end Test_Enumeration_Helper;

   procedure Test_String_Helpers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_10_constrained_strings.9 llr_9_val.36
      pragma Unreferenced (T);
      Name  : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => "name");
      Extra : constant Args.Argument_Access := Handle (Switch ("extra"));
      Picks : Text_Args.Value_Vector;
      NName : constant String := Name_Of (Name);
   begin
      Text_Args.Value_Vectors.Append (Picks, +"a");
      Text_Args.Value_Vectors.Append (Picks, +"b");

      Check_Value
        (Text_Args.When_One_Of_Requires (Name, Picks, [Extra]), Name, "OP_ONE_OF@1(" & NName & ",a|b)", "one-of");
      Check_Value
        (Text_Args.When_Length_In_Range_Forbids (Name, 2, 5, [Extra]),
         Name,
         "OP_LENGTH_IN_RANGE@1(" & NName & ",2,5)",
         "length range");
      Check_Value
        (Text_Args.When_Length_Less_Than_Requires (Name, 3, [Extra]),
         Name,
         "OP_LENGTH_LT@1(" & NName & ",3)",
         "length lt");
      Check_Value
        (Text_Args.When_Not_Value_Forbids (Name, +"root", [Extra]), Name, "OP_NE@1(" & NName & ",root)", "ne");
      Check_Value
        (Text_Args.When_Starts_With_Requires (Name, +"x-", [Extra]),
         Name,
         "OP_STARTS_WITH@1(" & NName & ",x-)",
         "starts");
      Check_Value
        (Text_Args.When_Contains_Forbids (Name, +"..", [Extra]), Name, "OP_CONTAINS@1(" & NName & ",..)", "contains");

      Assert_Effect (Text_Args.When_Ends_With_Forbids (Name, +".tmp", [Extra]), "OP_MUST_NOT_HAVE", Extra, "ends");
   end Test_String_Helpers;

   ---------------------------------------------------------------------------
   --  Composed generic rules
   ---------------------------------------------------------------------------

   procedure Test_Composed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.14 llr_9_val.15 llr_9_val.36
      pragma Unreferenced (T);
      use Conds;
      use Effects;
      A : constant Args.Argument_Access := Handle (Switch ("a"));
      B : constant Args.Argument_Access := Handle (Switch ("b"));
      X : constant Args.Argument_Access := Handle (Switch ("x"));
      Y : constant Args.Argument_Access := Handle (Switch ("y"));
      R : constant Rules.Typed_Rule :=
        Rules.Rule
          (Cond => (Present (A) or not Absent (B)) and Always,
           Eff  => Must_Have ([X]) and (Must_Not_Have ([Y]) or Fail_With_Message (+"boom")));
   begin
      Assert (R.Origin = Rules.Origin_Custom, "custom origin");

      --  (present a or not absent b) and always
      Assert
        (Cond_Trace (R)
         = "OP_AND@0[(OP_OR@1[(OP_PRESENT@2("
           & Name_Of (A)
           & "))(OP_NOT@2[(OP_ABSENT@3("
           & Name_Of (B)
           & "))])])(OP_ALWAYS@1)]",
         "condition: " & Cond_Trace (R));

      --  must-have x and (must-not-have y or fail "boom")
      Assert
        (Effect_Trace (R)
         = "OP_AND@0[(OP_MUST_HAVE@1("
           & Name_Of (X)
           & "))(OP_OR@1[(OP_MUST_NOT_HAVE@2("
           & Name_Of (Y)
           & "))(OP_FAIL@2(boom))])]",
         "effect: " & Effect_Trace (R));
   end Test_Composed_Rule;

   --  Typed and string conditions inside a composed rule; an opaque
   --  condition is Op_Unknown; Must_Have_One and Never
   procedure Test_Composed_Typed_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.13 llr_9_val.14 llr_9_val.15 llr_10_constrained_strings.8 llr_9_val.36
      pragma Unreferenced (T);
      Age    : constant Args.Argument_Access := Age_Args.Create_Option (Long_Name => "age");
      Name   : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => "name");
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
   begin
      --  or (in-range age, only-chars name) and (without-chars name, opaque)
      Assert
        (Cond_Trace (R)
         = "OP_AND@0[(OP_OR@1[(OP_IN_RANGE@2("
           & Name_Of (Age)
           & ",1,9))(OP_ONLY_CHARS@2("
           & Name_Of (Name)
           & ",abc))])(OP_AND@1[(OP_WITHOUT_CHARS@2("
           & Name_Of (Name)
           & ",!))(OP_UNKNOWN@2)])]",
         "condition: " & Cond_Trace (R));
      Assert
        (Effect_Trace (R) = "OP_MUST_HAVE_ONE@0(" & Name_Of (X) & "," & Name_Of (Y) & ")",
         "effect: must-have-one of two, got " & Effect_Trace (R));
      Assert (Cond_Trace (Rules.Rule (Conds.Never, Effects.Fail)) = "OP_NEVER@0", "never");
      Assert (Cond_Trace (Rules.Rule (null, Effects.Fail)) = "OP_NEVER@0", "a null condition never applies");
   end Test_Composed_Typed_Rule;

   --  One leaf per operation, and the empty and messaged forms of fail.
   procedure Test_Description_Shapes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A      : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B      : constant Args.Argument_Access := Handle (Switch ("beta"));
      NA     : constant String := Args.Get_Long_Name (A);
      NB     : constant String := Args.Get_Long_Name (B);
      Pair   : Dsc.Handle_Vectors.Vector;
      Values : Dsc.Value_Vectors.Vector;
   begin
      Dsc.Handle_Vectors.Append (Pair, A);
      Dsc.Handle_Vectors.Append (Pair, B);
      Dsc.Value_Vectors.Append (Values, "x");
      Dsc.Value_Vectors.Append (Values, "y");

      Assert (Traced (Dsc.Unknown) = "OP_UNKNOWN@0", "unknown is one unknown leaf");
      Assert (Traced (Dsc.Always) = "OP_ALWAYS@0", "always");
      Assert (Traced (Dsc.Never) = "OP_NEVER@0", "never");
      Assert (Traced (Dsc.Present (A)) = "OP_PRESENT@0(" & NA & ")", "present");
      Assert (Traced (Dsc.Absent (A)) = "OP_ABSENT@0(" & NA & ")", "absent");
      Assert (Traced (Dsc.Equal (A, "")) = "OP_EQ@0(" & NA & ",)", "an empty compared value is kept");
      Assert (Traced (Dsc.Length_Less (A, "3")) = "OP_LENGTH_LT@0(" & NA & ",3)", "length less");
      Assert (Traced (Dsc.In_Range (A, "1", "9")) = "OP_IN_RANGE@0(" & NA & ",1,9)", "in range");
      Assert (Traced (Dsc.Length_In_Range (A, "2", "5")) = "OP_LENGTH_IN_RANGE@0(" & NA & ",2,5)", "length in range");
      Assert (Traced (Dsc.One_Of (A, Values)) = "OP_ONE_OF@0(" & NA & ",x|y)", "one of two values");
      Assert (Traced (Dsc.Must_Have (Pair)) = "OP_MUST_HAVE@0(" & NA & "," & NB & ")", "must have two handles");
      Assert (Traced (Dsc.Exactly_One (Pair)) = "OP_EXACTLY_ONE@0(" & NA & "," & NB & ")", "exactly one of two");
      Assert (Traced (Dsc.Fail ("")) = "OP_FAIL@0()", "fail without a message");
      Assert (Traced (Dsc.Fail ("boom")) = "OP_FAIL@0(boom)", "fail with a message");
      Assert (Traced (Dsc.Less_Or_Equal (A, "5")) = "OP_LE@0(" & NA & ",5)", "less or equal");
      Assert (Traced (Dsc.Greater_Or_Equal (A, "5")) = "OP_GE@0(" & NA & ",5)", "greater or equal");
      Assert (Traced (Dsc.Length_Less_Or_Equal (A, "4")) = "OP_LENGTH_LE@0(" & NA & ",4)", "length less or equal");
      Assert (Traced (Dsc.Length_Greater (A, "4")) = "OP_LENGTH_GT@0(" & NA & ",4)", "length greater");
      Assert
        (Traced (Dsc.Length_Greater_Or_Equal (A, "4")) = "OP_LENGTH_GE@0(" & NA & ",4)", "length greater or equal");
      Assert (Traced (Dsc.Ends_With (A, "z")) = "OP_ENDS_WITH@0(" & NA & ",z)", "ends with");
      Assert (Traced (Dsc.Not_One_Of (A, Values)) = "OP_NOT_ONE_OF@0(" & NA & ",x|y)", "not one of two values");
      Assert
        (Traced (Dsc.Negate (Dsc.Unknown)) = "OP_NOT@0[(OP_UNKNOWN@1)]",
         "negating unknown: the unknown operand is materialised");
   end Test_Description_Shapes;

   --  Every constructor whose operands became UTF-8 keeps a non-ASCII value
   --  exactly (O-U5b-25): the traced text is the value's own octets.
   procedure Test_Description_Non_ASCII_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      --  U+00E9 (LATIN SMALL LETTER E WITH ACUTE) in UTF-8.
      Accent : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      A      : constant Args.Argument_Access := Handle (Switch ("alpha"));
      NA     : constant String := Args.Get_Long_Name (A);
      Values : Dsc.Value_Vectors.Vector;

      function Compared (Op : Dsc.Rule_Op) return String
      is (Dsc.Rule_Op'Image (Op) & "@0(" & NA & "," & Accent & ")");

      function Bounded (Op : Dsc.Rule_Op) return String
      is (Dsc.Rule_Op'Image (Op) & "@0(" & NA & "," & Accent & "," & Accent & ")");
   begin
      Dsc.Value_Vectors.Append (Values, Accent);
      Dsc.Value_Vectors.Append (Values, "x");

      Assert (Traced (Dsc.Equal (A, Accent)) = Compared (Dsc.Op_Eq), "equal keeps the value");
      Assert (Traced (Dsc.Not_Equal (A, Accent)) = Compared (Dsc.Op_Ne), "not equal keeps the value");
      Assert (Traced (Dsc.Less (A, Accent)) = Compared (Dsc.Op_Lt), "less keeps the value");
      Assert (Traced (Dsc.Less_Or_Equal (A, Accent)) = Compared (Dsc.Op_Le), "less or equal keeps the value");
      Assert (Traced (Dsc.Greater (A, Accent)) = Compared (Dsc.Op_Gt), "greater keeps the value");
      Assert (Traced (Dsc.Greater_Or_Equal (A, Accent)) = Compared (Dsc.Op_Ge), "greater or equal keeps the value");
      Assert (Traced (Dsc.Length_Less (A, Accent)) = Compared (Dsc.Op_Length_Lt), "length less keeps the value");
      Assert
        (Traced (Dsc.Length_Less_Or_Equal (A, Accent)) = Compared (Dsc.Op_Length_Le),
         "length less or equal keeps the value");
      Assert (Traced (Dsc.Length_Greater (A, Accent)) = Compared (Dsc.Op_Length_Gt), "length greater keeps the value");
      Assert
        (Traced (Dsc.Length_Greater_Or_Equal (A, Accent)) = Compared (Dsc.Op_Length_Ge),
         "length greater or equal keeps the value");
      Assert (Traced (Dsc.Starts_With (A, Accent)) = Compared (Dsc.Op_Starts_With), "starts with keeps the value");
      Assert (Traced (Dsc.Ends_With (A, Accent)) = Compared (Dsc.Op_Ends_With), "ends with keeps the value");
      Assert (Traced (Dsc.Contains (A, Accent)) = Compared (Dsc.Op_Contains), "contains keeps the value");
      Assert
        (Traced (Dsc.Only_Characters (A, Accent)) = Compared (Dsc.Op_Only_Chars), "only characters keeps the value");
      Assert
        (Traced (Dsc.Without_Characters (A, Accent)) = Compared (Dsc.Op_Without_Chars),
         "without characters keeps the value");
      Assert (Traced (Dsc.In_Range (A, Accent, Accent)) = Bounded (Dsc.Op_In_Range), "in range keeps both bounds");
      Assert
        (Traced (Dsc.Length_In_Range (A, Accent, Accent)) = Bounded (Dsc.Op_Length_In_Range),
         "length in range keeps both bounds");
      Assert
        (Traced (Dsc.One_Of (A, Values)) = "OP_ONE_OF@0(" & NA & "," & Accent & "|x)",
         "one of keeps the listed values in order");
      Assert
        (Traced (Dsc.Not_One_Of (A, Values)) = "OP_NOT_ONE_OF@0(" & NA & "," & Accent & "|x)",
         "not one of keeps the listed values in order");
      Assert (Traced (Dsc.Fail (Accent)) = "OP_FAIL@0(" & Accent & ")", "fail keeps the message");
   end Test_Description_Non_ASCII_Values;

   --  Composition is a value: operands are copied, the tree is read back in
   --  left-to-right order, a reused operand appears twice, and an operand
   --  that is itself a composite keeps its own shape.
   procedure Test_Description_Composition (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.36
      pragma Unreferenced (T);
      A     : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B     : constant Args.Argument_Access := Handle (Switch ("beta"));
      NA    : constant String := Args.Get_Long_Name (A);
      NB    : constant String := Args.Get_Long_Name (B);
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
      A      : constant Args.Argument_Access := Handle (Switch ("alpha"));
      B      : constant Args.Argument_Access := Handle (Switch ("beta"));
      C      : constant Args.Argument_Access := Handle (Switch ("gamma"));
      Values : Dsc.Value_Vectors.Vector;
      Tree   : constant Dsc.Description := Dsc.Conjoin (Dsc.Present (A), Dsc.Negate (Dsc.Absent (B)));
   begin
      Dsc.Value_Vectors.Append (Values, +"x");
      Dsc.Value_Vectors.Append (Values, +"y");
      Target := B;
      Assert (Mentions_Target (Tree), "a handle of a descendant is found");
      Assert (Mentions_Target (Dsc.Greater_Or_Equal (B, +"1")), "a compared handle is found");
      Assert (Mentions_Target (Dsc.In_Range (B, +"1", +"9")), "a bounded handle is found");
      Assert (Mentions_Target (Dsc.Not_One_Of (B, Values)), "a listed handle is found");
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
      Register_Routine
        (T, Test_Description_Non_ASCII_Values'Access, "Descriptions: non-ASCII values kept exactly per operation");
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
