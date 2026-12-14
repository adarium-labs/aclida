-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  Aclida.Terminal Capture Sink Tests — Implementation
--
--  Exercises the Capture sink: Open + Emit + Captured. We use
--  Color => Never to keep the output deterministic across hosts (the
--  Termicap snapshot inside Open is the real one for the runtime, but
--  Color=Never short-circuits the ANSI emission path).
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Ada.Characters.Latin_1;
with Ada.Environment_Variables;

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;

package body Aclida_Terminal_Capture_Tests is

   use type Aclida.Terminal.Sink_Kind;

   type Capture_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Capture_Test_Access is access all Capture_Test;

   overriding
   function Name (Self : Capture_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Capture_Test);

   procedure Test_Open_Capture_Has_Kind_Capture (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Capture_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Plain_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Line_Appends_LF (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Styled_With_Never_Is_Plain (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Line_Multi (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Has_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_NO_COLOR_Presence_Rule (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Capture_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal Capture Sink Tests");
   end Name;

   overriding
   procedure Register_Tests (Self : in out Capture_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Open_Capture_Has_Kind_Capture'Access, AUnit.Format ("Open (Capture).Kind_Of = Capture")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Empty_Capture_Starts_Empty'Access, AUnit.Format ("Captured starts empty after Open")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Emit_Plain_Round_Trip'Access, AUnit.Format ("Emit of Plain content round-trips via Captured")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Emit_Line_Appends_LF'Access, AUnit.Format ("Emit_Line appends a trailing LF")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Emit_Styled_With_Never_Is_Plain'Access,
          AUnit.Format ("Color=Never strips styling -- Captured is plain content")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_New_Line_Multi'Access, AUnit.Format ("New_Line (T, Count) appends Count LFs")));
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Width_Has_Default'Access, AUnit.Format ("Width snapshot has a sensible default")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_NO_COLOR_Presence_Rule'Access,
          AUnit.Format ("NO_COLOR: present-empty output is as absent, present non-empty gives plain output")));
   end Register_Tests;

   ----------------------------------------------------------------------------
   --  Test implementations
   ----------------------------------------------------------------------------

   procedure Test_Open_Capture_Has_Kind_Capture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only the Capture kind, not captured output (llr_39_nfr.4 capture clause)
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
   begin
      Assert
        (Aclida.Terminal.Kind_Of (Term) = Aclida.Terminal.Capture, "Open (Capture) should report Kind_Of = Capture");
   end Test_Open_Capture_Has_Kind_Capture;

   procedure Test_Empty_Capture_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts only an empty new capture, not captured output (llr_39_nfr.4 capture clause)
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
   begin
      Assert (Aclida.Terminal.Captured (Term)'Length = 0, "Captured should start empty");
   end Test_Empty_Capture_Starts_Empty;

   procedure Test_Emit_Plain_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the in-memory capture clause of llr_39_nfr.4, whose verification is review, not test
      pragma Unreferenced (T);
      Term  : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
      Input : constant Aclida.UTF_8.UTF_8_String := "hello capture";
   begin
      Aclida.Terminal.Emit (Term, Aclida.Terminal.Plain (Input));
      Assert (Aclida.Terminal.Captured (Term) = Input, "Captured should match the emitted plain content");
   end Test_Emit_Plain_Round_Trip;

   procedure Test_Emit_Line_Appends_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the in-memory capture clause of llr_39_nfr.4, whose verification is review, not test
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
   begin
      Aclida.Terminal.Emit_Line (Term, Aclida.Terminal.Plain ("hi"));
      declare
         Buf : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Captured (Term);
      begin
         Assert (Buf'Length = 3, "Length should be 'hi' + LF = 3");
         Assert (Buf (Buf'Last) = Ada.Characters.Latin_1.LF, "Last character should be LF");
      end;
   end Test_Emit_Line_Appends_LF;

   procedure Test_Emit_Styled_With_Never_Is_Plain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the in-memory capture clause of llr_39_nfr.4, whose verification is review, not test
      pragma Unreferenced (T);
      Term  : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
      Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      B     : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "ERROR");
   begin
      Aclida.Terminal.Emit (Term, B);
      Assert (Aclida.Terminal.Captured (Term) = "ERROR", "Captured should be the plain content when Color=Never");
   end Test_Emit_Styled_With_Never_Is_Plain;

   procedure Test_New_Line_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts the in-memory capture clause of llr_39_nfr.4, whose verification is review, not test
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
   begin
      Aclida.Terminal.New_Line (Term, Count => 3);
      Assert (Aclida.Terminal.Captured (Term)'Length = 3, "New_Line (Term, 3) should append three LF code points");
   end Test_New_Line_Multi;

   procedure Test_NO_COLOR_Presence_Rule (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: restores the caller's NO_COLOR and checks empty = absent; llr_17_env.51 is review (O-U3w-18)
      --  Named clause: "disable colour only when present with a non-empty value" (non-empty gives no ANSI sequence).
      --  Without a TTY this clause is asserted but cannot fail for the NO_COLOR gate itself (see the body comment).
      pragma Unreferenced (T);

      Esc : constant Character := Ada.Characters.Latin_1.ESC;

      function Has_Escape (Text : Aclida.UTF_8.UTF_8_String) return Boolean is
      begin
         for C of Text loop
            if C = Esc then
               return True;
            end if;
         end loop;
         return False;
      end Has_Escape;

      --  One styled span emitted to a capture sink opened with Color => Always. Without a TTY,
      --  Termicap.Capabilities.Get (cached per process) reports no colour, so the captured text is plain whatever
      --  NO_COLOR holds. Hence only the empty-versus-absent equality and the plain text are checked here; the case
      --  "absent -> colour on" is not observable without a TTY and is verified by W4 (Windows and e2e checks).
      function Styled_Capture return Aclida.UTF_8.UTF_8_String is
         Term  : Aclida.Terminal.Terminal :=
           Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Always);
         Style : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      begin
         Aclida.Terminal.Emit (Term, Aclida.Terminal.Styled (Style, "ERROR"));
         return Aclida.Terminal.Captured (Term);
      end Styled_Capture;

      --  The caller's NO_COLOR, present with its value or absent, is restored on every path.
      No_Was_Set : constant Boolean := Ada.Environment_Variables.Exists ("NO_COLOR");
      No_Saved   : constant String := (if No_Was_Set then Ada.Environment_Variables.Value ("NO_COLOR") else "");

      procedure Restore is
      begin
         if No_Was_Set then
            Ada.Environment_Variables.Set ("NO_COLOR", No_Saved);
         else
            Ada.Environment_Variables.Clear ("NO_COLOR");
         end if;
      end Restore;
   begin
      Ada.Environment_Variables.Clear ("NO_COLOR");
      declare
         Absent : constant Aclida.UTF_8.UTF_8_String := Styled_Capture;
      begin
         Ada.Environment_Variables.Set ("NO_COLOR", "");
         Assert (Ada.Environment_Variables.Exists ("NO_COLOR"), "the present-empty case really sets NO_COLOR");
         Assert (Styled_Capture = Absent, "a present-empty NO_COLOR gives the output of an absent one");

         Ada.Environment_Variables.Set ("NO_COLOR", "1");
         Assert (not Has_Escape (Styled_Capture), "a present non-empty NO_COLOR gives no ANSI sequence");
         Assert (Styled_Capture = "ERROR", "a present non-empty NO_COLOR gives plain content");
      end;
      Restore;
   exception
      when others =>
         Restore;
         raise;
   end Test_NO_COLOR_Presence_Rule;

   procedure Test_Width_Has_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: asserts Width >= 1 on a capture; no LLR states Aclida.Terminal.Width
      pragma Unreferenced (T);
      Term  : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture, Color => Aclida.Terminal.Never);
      Width : Integer := 0;
   begin
      Width := Aclida.Terminal.Width (Term);
      Assert (Width >= 1, "Width snapshot should be at least 1");
   end Test_Width_Has_Default;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Capture_Test_Access := new Capture_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_Capture_Tests;
