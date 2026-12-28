-------------------------------------------------------------------------------
--  Aclida.CLI.Ingress_Tests - the length check of the process ingress (A-U2-5)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Strings.Unbounded;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Ingress;
with Aclida.CLI.Ingress_Rejection;
with Aclida.CLI.Terminal_Seam;
with Aclida.CLI.String_Type_Text;
with Aclida.CLI.Text_Seam;
with Aclida.CLI.Validation.Descriptions;
with Aclida.Conversion;
with Aclida.Defaults;
with Aclida.Errors;
with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with String_Types;     use String_Types;

with Aclida_Test_Terminal;

package body Aclida.CLI.Ingress_Tests is

   package Ingress renames Aclida.CLI.Ingress;
   package Rejection renames Aclida.CLI.Ingress_Rejection;
   package Term renames Aclida_Test_Terminal;

   use AUnit.Test_Cases.Registration;
   use type Ada.Command_Line.Exit_Status;

   --  A non-static identity: the comparisons below are checked at run time (no
   --  always-true warning on the static bounds).
   function Same (N : Natural) return Natural
   is (N);

   function Same_Text (S : String) return String
   is (S);

   type Ingress_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case);

   procedure Test_Boundary_At_Argv_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_First_Oversized_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Reject_Message_And_Code (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Cursor_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Message_Text_Three_Cases (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Make_Error_Production_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Terminal_Seam_To_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Ill_Formed_Text_Described (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Ingress_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Process ingress length check (A-U2-5)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ingress_Test_Case) is
   begin
      Register_Routine (T, Test_Boundary_At_Argv_Limit'Access, "Test Length_OK at Argv_Limit and +1");
      Register_Routine (T, Test_First_Oversized_Small_Limit'Access, "Test First_Oversized with a limit of 9");
      Register_Routine (T, Test_Reject_Message_And_Code'Access, "Test the rejection: U0 message and usage exit code");
      Register_Routine (T, Test_Cursor_Small_Limit'Access, "Test the cursor outcome with a limit of 9");
      Register_Routine
        (T, Test_Message_Text_Three_Cases'Access, "Test Message_Text: replaced, kept, fixed text (limit 4)");
      Register_Routine
        (T, Test_Make_Error_Production_Limit'Access, "Test Make_Error at the production limit (exact messages)");
      Register_Routine
        (T, Test_Terminal_Seam_To_Text'Access, "Test Terminal_Seam.To_Text and its test facade (O-U4-7)");
      Register_Routine
        (T, Test_Ill_Formed_Text_Described'Access, "Descriptions: an ill-formed text is described with U+FFFD");
   end Register_Tests;

   --  The bound of the ingress: a value of Argv_Limit octets is accepted, one octet
   --  more is rejected.
   procedure Test_Boundary_At_Argv_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Limit : constant Natural := Same (Ingress.Argv_Limit);
   begin
      Assert (Ingress.Length_OK (Same (Limit), Limit), "a value of Argv_Limit octets is accepted");
      Assert (not Ingress.Length_OK (Same (Limit) + 1, Limit), "a value of Argv_Limit + 1 octets is rejected");
   end Test_Boundary_At_Argv_Limit;

   --  The decision Run takes, at a small limit: 10 octets against 9 selects that
   --  argument; 9 octets and an empty list select none.
   procedure Test_First_Oversized_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Ten        : constant Ingress.Length_Array := [1 => Same (10)];
      Mixed      : constant Ingress.Length_Array := [Same (3), Same (10), Same (2)];
      Nine       : constant Ingress.Length_Array := [1 => Same (9)];
      Few        : constant Ingress.Length_Array := [Same (1), Same (2), Same (3)];
      Empty      : constant Ingress.Length_Array (1 .. 0) := [others => 0];
      Limit_Nine : constant Natural := Same (9);
   begin
      Assert (Ingress.First_Oversized (Ten, Limit_Nine) = 1, "10 octets against 9: the first (only) argument");
      Assert (Ingress.First_Oversized (Mixed, Limit_Nine) = 2, "the second of three is the first above 9");
      Assert (Ingress.First_Oversized (Nine, Limit_Nine) = 0, "9 octets against 9 is not oversized");
      Assert (Ingress.First_Oversized (Few, Limit_Nine) = 0, "no argument above 9 gives 0");
      Assert (Ingress.First_Oversized (Empty, Limit_Nine) = 0, "an empty list gives 0");
   end Test_First_Oversized_Small_Limit;

   --  The rejection emits the U0 message (with its line end) on the stderr, and
   --  sets the usage code it is given (the usage code of the root command is
   --  computed by the caller: 64 under the sysexits style, the plain usage code
   --  otherwise).
   procedure Test_Reject_Message_And_Code (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Ten        : constant Ingress.Length_Array := [1 => Same (10)];
      Sysexits   : constant Aclida.Defaults.Exit_Code := 64;
      Plain_Code : constant Aclida.Defaults.Exit_Code := Aclida.Defaults.Exit_Usage_Error;
      Err_Sink   : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Plain  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Code       : Aclida.Defaults.Exit_Code;
   begin
      Assert (Ingress.First_Oversized (Ten, Same (9)) = 1, "the run would reject argument 1");
      Rejection.Reject_Oversized (Err_Sink, Sysexits, Code);
      Assert (Code = 64, "the sysexits usage code is 64");
      Assert
        (To_UTF_8 (Term.Captured (Err_Sink)) = Ingress.Oversized_Message & ASCII.LF,
         "the U0 message, exactly, on the stderr");
      Rejection.Reject_Oversized (Err_Plain, Plain_Code, Code);
      Assert (Code = Plain_Code, "the plain usage code is returned as given");
      Assert
        (To_UTF_8 (Term.Captured (Err_Plain)) = Ingress.Oversized_Message & ASCII.LF,
         "the same message under the plain usage code");
   end Test_Reject_Message_And_Code;

   --  The cursor outcome at a small limit: an oversized value is a failure (the
   --  caller keeps the default cursor), a value within the limit parses.
   procedure Test_Cursor_Small_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Limit_Nine : constant Natural := Same (9);
   begin
      Assert
        (Aclida.Conversion.Integer_Results.Is_Failure (Ingress.Cursor_Value ("1234567890", Limit_Nine)),
         "10 octets against 9: a failure, the default cursor is kept");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (Ingress.Cursor_Value ("3", Limit_Nine)) = 3,
         "a value within the limit parses: 3");
      Assert
        (Aclida.Conversion.Integer_Results.Get_Value (Ingress.Cursor_Value ("123456789", Limit_Nine)) = 123456789,
         "9 octets against 9 parse: 123456789");
      declare
         CAFE_CHECK : constant String :=
           "caf"
           & Character'Val (16#C3#)
           & Character'Val (16#A9#)
           & ' '
           & Character'Val (16#E2#)
           & Character'Val (16#9C#)
           & Character'Val (16#93#);
         Outcome    : constant Aclida.Conversion.Integer_Results.Result :=
           Ingress.Cursor_Value (CAFE_CHECK, Ingress.Argv_Limit);
         Message    : constant String := Aclida.Errors.Message (Aclida.Conversion.Integer_Results.Get_Error (Outcome));
      begin
         Assert (Aclida.Conversion.Integer_Results.Is_Failure (Outcome), "a non-numeric text is a failure");
         Assert
           (Message'Length >= CAFE_CHECK'Length
            and then Message (Message'Last - CAFE_CHECK'Length .. Message'Last - 1) = CAFE_CHECK,
            "the failure message carries the octets of the text");
      end;
   end Test_Cursor_Small_Limit;

   --  The three cases of a message text, at a limit of 4 octets (no large allocation).
   procedure Test_Message_Text_Three_Cases (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, message above the conversion limit: no LLR states the message limit (O-U3-11)
      pragma Unreferenced (T);
      package Seam renames Aclida.CLI.Text_Seam;
      Limit_Four  : constant Natural := Same (4);
      Bad_Byte    : constant Character := Character'Val (16#FF#);
      Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
   begin
      Assert
        (Seam.Message_Text ("ab" & Bad_Byte & "d", Limit_Four) = "ab" & Replacement & "d",
         "within the limit, an ill-formed octet is replaced by U+FFFD");
      Assert (Seam.Message_Text ("abcd", Limit_Four) = "abcd", "within the limit, a well-formed text is unchanged");
      Assert
        (Seam.Message_Text ("abcde", Limit_Four) = "abcde", "above the limit and well formed: the octets, exactly");
      Assert
        (Seam.Message_Text ("ab" & Bad_Byte & "de", Limit_Four) = Seam.OVERSIZED_MALFORMED_MESSAGE,
         "above the limit and ill formed: the fixed text");
      Assert
        (Seam.OVERSIZED_MALFORMED_MESSAGE
         = Same_Text ("Original diagnostic omitted: malformed UTF-8 in a message above the conversion limit."),
         "the fixed text, exactly");
   end Test_Message_Text_Three_Cases;

   --  The terminal seam and its test facade give the same text: an ill-formed
   --  sequence (C3 28) becomes U+FFFD then "(", a valid multi-octet text is kept.
   procedure Test_Terminal_Seam_To_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, the terminal seam of the CLI text is not stated by an LLR (O-U4-7)
      pragma Unreferenced (T);
      package Seam renames Aclida.CLI.Terminal_Seam;
      Ill_Formed  : constant String := Character'Val (16#C3#) & "(";
      Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);
      Cafe        : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
      --  "café ✓": C3 A9 20 E2 9C 93.
      Cafe_Check  : constant String :=
        "caf"
        & Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & ' '
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Bad         : constant String_Type := To_String_Type (Ill_Formed);
      Good        : constant String_Type := To_String_Type (Cafe);
   begin
      Assert (Term.To_Text (Bad) = Replacement & "(", "facade: C3 28 becomes U+FFFD then (");
      Assert
        (Aclida.Terminal.Text (Seam.Plain (Cafe_Check)) = Cafe_Check, "seam Plain: non-ASCII text octet for octet");
      Assert
        (Aclida.Terminal.Text (Seam.Styled (Aclida.Style.Default_Style, Cafe_Check)) = Cafe_Check,
         "seam Styled: non-ASCII text octet for octet");
      Assert (Term.To_Text (Good) = Cafe, "a valid multi-octet text is kept");
   end Test_Terminal_Seam_To_Text;

   --  Make_Error (String_Type) with the production limit: a short message, well formed or not.
   procedure Test_Make_Error_Production_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, message above the conversion limit: no LLR states the message limit (O-U3-11)
      pragma Unreferenced (T);
      Bad_Byte : constant Character := Character'Val (16#FF#);
   begin
      Assert
        (Aclida.Errors.Get_Message (Aclida.CLI.String_Type_Text.Make_Error (To_String_Type ("bad value")))
         = "bad value",
         "a short well-formed message is kept");
      Assert
        (Aclida.Errors.Get_Message (Aclida.CLI.String_Type_Text.Make_Error (To_String_Type ("x" & Bad_Byte)))
         = "x" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#),
         "a short ill-formed message gets U+FFFD");
   end Test_Make_Error_Production_Limit;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test_Case));
      return Result;
   end Suite;

   --  An ill-formed application text reaches a description through the seam
   --  (O-U5b-25): the described text carries U+FFFD in its place.  Descriptions
   --  never validate, so only the described text changes.
   Described_Text : Ada.Strings.Unbounded.Unbounded_String;

   procedure Capture_Fail (Message : Aclida.UTF_8.UTF_8_String; Depth : Natural) is
      pragma Unreferenced (Depth);
   begin
      Ada.Strings.Unbounded.Set_Unbounded_String (Described_Text, Message);
   end Capture_Fail;

   procedure Ignore_Constant (Op : Aclida.CLI.Validation.Descriptions.Rule_Op; Depth : Natural) is
      pragma Unreferenced (Op, Depth);
   begin
      null;
   end Ignore_Constant;

   procedure Ignore_Argument
     (Op    : Aclida.CLI.Validation.Descriptions.Rule_Op;
      Arg   : Aclida.CLI.Validation.Descriptions.Argument_Access;
      Depth : Natural)
   is
      pragma Unreferenced (Op, Arg, Depth);
   begin
      null;
   end Ignore_Argument;

   procedure Ignore_Compared
     (Op    : Aclida.CLI.Validation.Descriptions.Rule_Op;
      Arg   : Aclida.CLI.Validation.Descriptions.Argument_Access;
      Value : Aclida.UTF_8.UTF_8_String;
      Depth : Natural)
   is
      pragma Unreferenced (Op, Arg, Value, Depth);
   begin
      null;
   end Ignore_Compared;

   procedure Ignore_Bounded
     (Op      : Aclida.CLI.Validation.Descriptions.Rule_Op;
      Arg     : Aclida.CLI.Validation.Descriptions.Argument_Access;
      Minimum : Aclida.UTF_8.UTF_8_String;
      Maximum : Aclida.UTF_8.UTF_8_String;
      Depth   : Natural)
   is
      pragma Unreferenced (Op, Arg, Minimum, Maximum, Depth);
   begin
      null;
   end Ignore_Bounded;

   procedure Ignore_Listed
     (Op     : Aclida.CLI.Validation.Descriptions.Rule_Op;
      Arg    : Aclida.CLI.Validation.Descriptions.Argument_Access;
      Values : Aclida.CLI.Validation.Descriptions.Value_Vectors.Vector;
      Depth  : Natural)
   is
      pragma Unreferenced (Op, Arg, Values, Depth);
   begin
      null;
   end Ignore_Listed;

   procedure Ignore_Handles
     (Op    : Aclida.CLI.Validation.Descriptions.Rule_Op;
      Args  : Aclida.CLI.Validation.Descriptions.Handle_Vectors.Vector;
      Depth : Natural)
   is
      pragma Unreferenced (Op, Args, Depth);
   begin
      null;
   end Ignore_Handles;

   procedure Ignore_Enter (Op : Aclida.CLI.Validation.Descriptions.Rule_Op; Depth : Natural) is
      pragma Unreferenced (Op, Depth);
   begin
      null;
   end Ignore_Enter;

   procedure Ignore_Enter_Child (Depth : Natural) is
      pragma Unreferenced (Depth);
   begin
      null;
   end Ignore_Enter_Child;

   procedure Ignore_Leave_Child (Depth : Natural) is
      pragma Unreferenced (Depth);
   begin
      null;
   end Ignore_Leave_Child;

   procedure Walk_Fail is new
     Aclida.CLI.Validation.Descriptions.Walk
       (On_Constant     => Ignore_Constant,
        On_Argument     => Ignore_Argument,
        On_Compared     => Ignore_Compared,
        On_Bounded      => Ignore_Bounded,
        On_Listed       => Ignore_Listed,
        On_Handles      => Ignore_Handles,
        On_Fail         => Capture_Fail,
        Enter_Composite => Ignore_Enter,
        Enter_Child     => Ignore_Enter_Child,
        Leave_Child     => Ignore_Leave_Child,
        Leave_Composite => Ignore_Enter);

   procedure Test_Ill_Formed_Text_Described (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: texte décrit par la frontière (O-U5b-25), aucune LLR dédiée
      pragma Unreferenced (T);
      --  0xFF is never well-formed UTF-8; the seam replaces it by one U+FFFD.
      Bad      : constant String_Type := To_String_Type ("ab" & Character'Val (16#FF#) & "c");
      Replaced : constant String :=
        "ab" & Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#) & "c";
   begin
      Walk_Fail (Aclida.CLI.Validation.Descriptions.Fail (Aclida.CLI.String_Type_Text.Message_Text_Of (Bad)), 0);
      Assert
        (Ada.Strings.Unbounded.To_String (Described_Text) = Replaced,
         "the described message carries U+FFFD for the ill-formed octet");
   end Test_Ill_Formed_Text_Described;

end Aclida.CLI.Ingress_Tests;
