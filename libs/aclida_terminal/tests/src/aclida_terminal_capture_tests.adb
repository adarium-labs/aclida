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
with String_Types;     use String_Types;

with Aclida.Style;
with Aclida.Terminal;

package body Aclida_Terminal_Capture_Tests is

   use type Aclida.Terminal.Sink_Kind;

   type Capture_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Capture_Test_Access is access all Capture_Test;

   overriding function Name (Self : Capture_Test) return AUnit.Message_String;
   overriding procedure Register_Tests (Self : in out Capture_Test);

   procedure Test_Open_Capture_Has_Kind_Capture (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Empty_Capture_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Plain_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Line_Appends_LF (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Emit_Styled_With_Never_Is_Plain (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_New_Line_Multi (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Has_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding function Name (Self : Capture_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal Capture Sink Tests");
   end Name;

   overriding procedure Register_Tests (Self : in out Capture_Test) is
   begin
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Open_Capture_Has_Kind_Capture'Access,
          AUnit.Format ("Open (Capture).Kind_Of = Capture")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Empty_Capture_Starts_Empty'Access,
          AUnit.Format ("Captured starts empty after Open")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Emit_Plain_Round_Trip'Access,
          AUnit.Format ("Emit of Plain content round-trips via Captured")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Emit_Line_Appends_LF'Access,
          AUnit.Format ("Emit_Line appends a trailing LF")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Emit_Styled_With_Never_Is_Plain'Access,
          AUnit.Format ("Color=Never strips styling -- Captured is plain content")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_New_Line_Multi'Access,
          AUnit.Format ("New_Line (T, Count) appends Count LFs")));
      AUnit.Test_Cases.Add_Routine (Self,
        (Test_Width_Has_Default'Access,
          AUnit.Format ("Width snapshot has a sensible default")));
   end Register_Tests;

   ----------------------------------------------------------------------------
   --  Test implementations
   ----------------------------------------------------------------------------

   procedure Test_Open_Capture_Has_Kind_Capture (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
   begin
      Assert
        (Aclida.Terminal.Kind_Of (Term) = Aclida.Terminal.Capture,
         "Open (Capture) should report Kind_Of = Capture");
   end Test_Open_Capture_Has_Kind_Capture;

   procedure Test_Empty_Capture_Starts_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
   begin
      Assert (Length (Aclida.Terminal.Captured (Term)) = 0,
        "Captured should start empty");
   end Test_Empty_Capture_Starts_Empty;

   procedure Test_Emit_Plain_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
      Input : constant String_Type := To_String_Type ("hello capture");
   begin
      Aclida.Terminal.Emit (Term, Aclida.Terminal.Plain (Input));
      Assert (Aclida.Terminal.Captured (Term) = Input,
        "Captured should match the emitted plain content");
   end Test_Emit_Plain_Round_Trip;

   procedure Test_Emit_Line_Appends_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
   begin
      Aclida.Terminal.Emit_Line
        (Term, Aclida.Terminal.Plain (To_String_Type ("hi")));
      declare
         Buf : constant String_Type := Aclida.Terminal.Captured (Term);
         Last : constant Character_Type := Element (Buf, Length (Buf));
      begin
         Assert (Length (Buf) = 3, "Length should be 'hi' + LF = 3");
         Assert
           (Last = Character_Type'Val (Character'Pos (ASCII.LF)),
            "Last character should be LF");
      end;
   end Test_Emit_Line_Appends_LF;

   procedure Test_Emit_Styled_With_Never_Is_Plain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
      Style : constant Aclida.Style.Style_Type :=
        Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      B : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Styled (Style, To_String_Type ("ERROR"));
   begin
      Aclida.Terminal.Emit (Term, B);
      Assert (Aclida.Terminal.Captured (Term) = To_String_Type ("ERROR"),
        "Captured should be the plain content when Color=Never");
   end Test_Emit_Styled_With_Never_Is_Plain;

   procedure Test_New_Line_Multi (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
   begin
      Aclida.Terminal.New_Line (Term, Count => 3);
      Assert (Length (Aclida.Terminal.Captured (Term)) = 3,
        "New_Line (Term, 3) should append three LF code points");
   end Test_New_Line_Multi;

   procedure Test_Width_Has_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Term : Aclida.Terminal.Terminal :=
        Aclida.Terminal.Open (Kind => Aclida.Terminal.Capture,
                              Color => Aclida.Terminal.Never);
   begin
      Assert (Aclida.Terminal.Width (Term) >= 1,
        "Width snapshot should be at least 1");
   end Test_Width_Has_Default;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
      T : constant Capture_Test_Access := new Capture_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_Capture_Tests;
