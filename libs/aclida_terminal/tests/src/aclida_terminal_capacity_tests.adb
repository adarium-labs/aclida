-------------------------------------------------------------------------------
--  Aclida.Terminal Capacity Tests - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with Ada.Characters.Latin_1;

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;

package body Aclida_Terminal_Capacity_Tests is

   package Term renames Aclida.Terminal;

   subtype UTF8 is Aclida.UTF_8.UTF_8_String;

   LF : constant Character := Ada.Characters.Latin_1.LF;

   --  U+00E9 (two octets) and U+2192 (three octets), spelled as octets so
   --  that the test sources stay ASCII.
   E_ACUTE : constant UTF8 := Character'Val (16#C3#) & Character'Val (16#A9#);
   ARROW   : constant UTF8 := Character'Val (16#E2#) & Character'Val (16#86#) & Character'Val (16#92#);

   type Capacity_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Capacity_Test_Access is access all Capacity_Test;

   overriding
   function Name (Self : Capacity_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Capacity_Test);

   --  Test prototypes

   procedure Test_Byte_Length_Counts_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Concat_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append_Newline_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Repeat_Plain_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Repeat_Plain_Pre_Violated (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Count_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Post_Values (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Indent_Pre_Violated (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Capacity_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal Capacity Tests");
   end Name;

   overriding
   procedure Register_Tests (Self : in out Capacity_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Byte_Length_Counts_Octets'Access, AUnit.Format ("Byte_Length counts octets, not code points")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Concat_Byte_Length'Access, AUnit.Format ("Concat and & add the octet lengths")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Append_Newline_Byte_Length'Access, AUnit.Format ("Append_Newline adds one octet")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Repeat_Plain_Byte_Length'Access, AUnit.Format ("Repeat_Plain yields N * C'Length octets")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Repeat_Plain_Pre_Violated'Access,
          AUnit.Format ("Repeat_Plain rejects N above Natural'Last / C'Length")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Indent_Count_Values'Access, AUnit.Format ("Indent_Count is 1 plus the non-terminal LF octets")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Indent_Post_Values'Access, AUnit.Format ("Indent result has Byte_Length + By * Indent_Count")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Indent_Pre_Violated'Access, AUnit.Format ("Indent rejects By beyond the octet capacity")));
   end Register_Tests;

   procedure Test_Byte_Length_Counts_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.1
      pragma Unreferenced (T);
   begin
      Assert (Term.Byte_Length (Term.Empty_Buffer) = 0, "the empty buffer has no octet");
      Assert (Term.Byte_Length (Term.Plain ("a" & E_ACUTE & ARROW)) = 6, "1 + 2 + 3 octets");
      Assert
        (Term.Byte_Length (Term.Styled (Aclida.Style.New_Style.With_Bold, E_ACUTE)) = 2,
         "a styled span does not change the octet length of its text");
   end Test_Byte_Length_Counts_Octets;

   --  The precondition of Concat is not exercised here: reaching it needs a
   --  buffer of about 2 GiB. It is verified by review (llr_41_terminal_capacity.1).
   procedure Test_Concat_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.1
      pragma Unreferenced (T);
      L : constant Term.Terminal_Buffer := Term.Plain (E_ACUTE);
      R : constant Term.Terminal_Buffer := Term.Plain (ARROW);
   begin
      Assert (Term.Byte_Length (Term.Concat (L, R)) = 5, "Concat: 2 + 3 octets");
      Assert (Term.Byte_Length (Term."&" (L, R)) = 5, "& is Concat: 2 + 3 octets");
      Assert
        (Term.Byte_Length (Term.Concat (Term.Empty_Buffer, Term.Empty_Buffer)) = 0,
         "Concat of two empty buffers has no octet");
   end Test_Concat_Byte_Length;

   --  The precondition of Append_Newline (Byte_Length < Natural'Last) is not
   --  exercised here: reaching it needs a buffer of about 2 GiB. It is verified
   --  by review (llr_41_terminal_capacity.2).
   procedure Test_Append_Newline_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.2
      pragma Unreferenced (T);
   begin
      Assert (Term.Byte_Length (Term.Append_Newline (Term.Plain ("ab"))) = 3, "2 + one LF");
      Assert (Term.Text (Term.Append_Newline (Term.Empty_Buffer)) = UTF8'(1 => LF), "the empty buffer gets one LF");
      Assert (Term.Byte_Length (Term.Append_Newline (Term.Empty_Buffer)) = 1, "one octet on the empty buffer");
   end Test_Append_Newline_Byte_Length;

   procedure Test_Repeat_Plain_Byte_Length (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.4
      pragma Unreferenced (T);
   begin
      Assert (Term.Byte_Length (Term.Repeat_Plain (E_ACUTE, 3)) = 6, "3 * 2 octets");
      Assert (Term.Text (Term.Repeat_Plain (E_ACUTE, 2)) = E_ACUTE & E_ACUTE, "the scalar is repeated");
      Assert (Term.Byte_Length (Term.Repeat_Plain ("a", 0)) = 0, "zero repetitions have no octet");
   end Test_Repeat_Plain_Byte_Length;

   procedure Test_Repeat_Plain_Pre_Violated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.4
      pragma Unreferenced (T);
      Raised : Boolean := False;
   begin
      --  The Pre is evaluated before the body: no buffer of 2**31 octets is built.
      begin
         Assert (Term.Byte_Length (Term.Repeat_Plain (E_ACUTE, Natural'Last / 2 + 1)) > 0, "not reached");
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "N * C'Length above Natural'Last must violate the precondition");
   end Test_Repeat_Plain_Pre_Violated;

   procedure Test_Indent_Count_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.3
      pragma Unreferenced (T);
   begin
      Assert (Term.Indent_Count (Term.Empty_Buffer) = 1, "the empty buffer is indented once");
      Assert (Term.Indent_Count (Term.Plain ("a")) = 1, "no LF: one line");
      Assert (Term.Indent_Count (Term.Plain ("a" & LF & "b")) = 2, "one inner LF: two lines");
      Assert (Term.Indent_Count (Term.Plain ("a" & LF)) = 1, "a terminal LF starts no line");
      Assert (Term.Indent_Count (Term.Plain ("a" & LF & LF & "b")) = 3, "two inner LF: three lines");
      Assert (Term.Indent_Count (Term.Plain (LF & LF)) = 2, "only the first LF is inner");
      Assert (Term.Indent_Count (Term.Plain (UTF8'(1 => LF))) = 1, "a lone terminal LF: one line");
      Assert (Term.Indent_Count (Term.Plain (E_ACUTE & LF & "b")) = 2, "multi-octet text: one inner LF");
   end Test_Indent_Count_Values;

   procedure Test_Indent_Post_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.3
      pragma Unreferenced (T);
      Two_Lines : constant Term.Terminal_Buffer := Term.Plain ("a" & LF & "b" & LF);
      Indented  : constant Term.Terminal_Buffer := Term.Indent (Two_Lines, 2);
   begin
      Assert (Term.Text (Indented) = "  a" & LF & "  b" & LF, "indent before each line, not after the terminal LF");
      Assert (Term.Byte_Length (Indented) = 4 + 2 * 2, "Byte_Length (B) + By * Indent_Count (B)");
      Assert (Term.Text (Term.Indent (Term.Empty_Buffer, 3)) = "   ", "the empty buffer gets one indent");
      Assert (Term.Byte_Length (Term.Indent (Term.Empty_Buffer, 3)) = 3, "0 + 3 * 1");
      Assert (Term.Text (Term.Indent (Term.Plain ("a" & LF), 2)) = "  a" & LF, "a terminal LF only");
      Assert (Term.Byte_Length (Term.Indent (Term.Plain ("a"), 0)) = 1, "By = 0 is the identity");
      Assert
        (Term.Text (Term.Indent (Term.Plain (E_ACUTE & LF & ARROW), 1)) = " " & E_ACUTE & LF & " " & ARROW,
         "multi-octet text: one indent after the inner LF");
      Assert
        (Term.Byte_Length (Term.Indent (Term.Plain (E_ACUTE & LF & ARROW), 1)) = 6 + 1 * 2,
         "Byte_Length (B) + By * Indent_Count (B) with multi-octet text");
   end Test_Indent_Post_Values;

   procedure Test_Indent_Pre_Violated (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_41_terminal_capacity.3
      pragma Unreferenced (T);
      Raised : Boolean := False;
   begin
      begin
         Assert (Term.Byte_Length (Term.Indent (Term.Plain ("a"), Natural'Last)) > 0, "not reached");
      exception
         when Ada.Assertions.Assertion_Error =>
            Raised := True;
      end;
      Assert (Raised, "By above Natural'Last - Byte_Length (B) must violate the precondition");
   end Test_Indent_Pre_Violated;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Capacity_Test_Access := new Capacity_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_Capacity_Tests;
