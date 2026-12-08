-------------------------------------------------------------------------------
--  Aclida.Style Background_Mode Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Environment note (accepted residual, Q1):
--    Current_Background_Mode probes the terminal with Termicap, which opens
--    /dev/tty unconditionally and waits for an OSC 11 reply.  The tests below
--    expect Unknown.  The COLORFGBG guard clears the environment fallback, but
--    a terminal that answers OSC 11 still yields Dark or Light, so running this
--    binary by hand in such a terminal fails the two non-TTY tests.  The
--    Makefile (test and coverage-test recipes) launches the binary detached
--    from its controlling terminal through tools/run_detached.py, which makes
--    the probe fail fast; that is the supported way to run it.

--  Requirements Verification:
--    @relation(FUNC-STYLE-060) @relation(FUNC-STYLE-061)
--    @relation(FUNC-STYLE-063)

with Ada.Finalization;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.Style;
with Aclida.UTF_8;
with Ada.Environment_Variables;

package body Aclida_Style_Background_Mode_Tests is

   package Style renames Aclida.Style;
   --  Environment access of the COLORFGBG scope guard (Boolean-returning forms).
   function Env_Exists (Name : String) return Boolean renames Ada.Environment_Variables.Exists;
   function Get_Env (Name : String) return String renames Ada.Environment_Variables.Value;

   function Set_Env (Name, Value : String) return Boolean is
   begin
      Ada.Environment_Variables.Set (Name, Value);
      return True;
   end Set_Env;

   function Clear_Env (Name : String) return Boolean is
   begin
      Ada.Environment_Variables.Clear (Name);
      return True;
   end Clear_Env;
   use type Style.Background_Mode;
   use type Style.Background_Detection_Strategy;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Background_Mode_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Background_Mode_Test_Access is access all Background_Mode_Test;

   overriding
   function Name (T : Background_Mode_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Background_Mode_Test);

   ---------------------------------------------------------------------------
   --  COLORFGBG isolation
   --
   --  Detect_Theme falls back to the COLORFGBG environment variable when the
   --  OSC 11 probe yields nothing, so a caller's COLORFGBG (Paseo terminals
   --  export 15;0) turns an Unknown expectation into Dark or Light.  The guard
   --  clears COLORFGBG for its lifetime and restores the caller's value, or
   --  its absence, on scope exit.  Finalize runs on normal exit and on
   --  exception propagation, so the environment is always restored.
   ---------------------------------------------------------------------------

   type COLORFGBG_Guard is new Ada.Finalization.Limited_Controlled with record
      Was_Set : Boolean := False;
      Saved_Last : Natural := 0;
      Saved      : String (1 .. 256);
   end record;

   overriding
   procedure Initialize (Self : in out COLORFGBG_Guard);

   overriding
   procedure Finalize (Self : in out COLORFGBG_Guard);

   COLORFGBG_Name : constant Aclida.UTF_8.UTF_8_String := "COLORFGBG";

   overriding
   procedure Initialize (Self : in out COLORFGBG_Guard) is
   begin
      Self.Was_Set := Env_Exists (COLORFGBG_Name);
      if Self.Was_Set then
         declare
            Value : constant String := Get_Env (COLORFGBG_Name);
         begin
            Self.Saved_Last := Value'Length;
            Self.Saved (1 .. Value'Length) := Value;
         end;
      end if;
      Assert (Clear_Env (COLORFGBG_Name), "COLORFGBG must be clearable for the test scope");
   end Initialize;

   overriding
   procedure Finalize (Self : in out COLORFGBG_Guard) is
      Restored : Boolean;
   begin
      if Self.Was_Set then
         Restored := Set_Env (COLORFGBG_Name, Self.Saved (1 .. Self.Saved_Last));
      else
         Restored := Clear_Env (COLORFGBG_Name);
      end if;
      pragma Unreferenced (Restored);
   end Finalize;

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-060: Background_Mode enum literals
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Unknown_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Dark_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Light_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Unknown_Is_First_Literal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Literals_Are_Distinct (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Succ_Unknown_Is_Dark (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Succ_Dark_Is_Light (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-063: Current_Background_Mode
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-063)
   procedure Test_Current_Background_Mode_Returns_Background_Mode (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-063)
   procedure Test_Current_Background_Mode_Is_Unknown_Without_Tty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-063)
   procedure Test_Environment_Guard_Restores_COLORFGBG (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-061: Refresh_Background_Cache
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-061)
   procedure Test_Refresh_Background_Cache_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-061)
   procedure Test_Current_Background_Mode_After_Refresh_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — OQ-V2-2: Background_Detection_Strategy
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-061)
   procedure Test_Set_Strategy_To_Cached_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-061)
   procedure Test_Set_Strategy_To_Always_Check_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Background_Mode_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Background_Mode Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Background_Mode_Test) is
   begin
      --  Background_Mode enumeration (FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Has_Unknown_Literal'Access,
          AUnit.Format ("Background_Mode: Unknown literal exists"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Has_Dark_Literal'Access,
          AUnit.Format ("Background_Mode: Dark literal exists"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Has_Light_Literal'Access,
          AUnit.Format ("Background_Mode: Light literal exists"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Unknown_Is_First_Literal'Access,
          AUnit.Format ("Background_Mode'First = Unknown (safe default)"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Literals_Are_Distinct'Access,
          AUnit.Format ("Background_Mode: Unknown, Dark, Light are all distinct"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Succ_Unknown_Is_Dark'Access,
          AUnit.Format ("Background_Mode'Succ (Unknown) = Dark"))); --  @relation(FUNC-STYLE-060)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Background_Mode_Succ_Dark_Is_Light'Access,
          AUnit.Format ("Background_Mode'Succ (Dark) = Light"))); --  @relation(FUNC-STYLE-060)

      --  Current_Background_Mode (FUNC-STYLE-063)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Current_Background_Mode_Returns_Background_Mode'Access,
          AUnit.Format
            ("Current_Background_Mode is callable and returns Background_Mode"))); --  @relation(FUNC-STYLE-063)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Current_Background_Mode_Is_Unknown_Without_Tty'Access,
          AUnit.Format
            ("Current_Background_Mode returns Unknown in non-TTY environment"))); --  @relation(FUNC-STYLE-063)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Environment_Guard_Restores_COLORFGBG'Access,
          AUnit.Format ("COLORFGBG guard clears on entry and restores on exit"))); --  @relation(FUNC-STYLE-063)

      --  Refresh_Background_Cache (FUNC-STYLE-061)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Refresh_Background_Cache_Does_Not_Raise'Access,
          AUnit.Format ("Refresh_Background_Cache can be called without exception"))); --  @relation(FUNC-STYLE-061)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Current_Background_Mode_After_Refresh_Is_Unknown'Access,
          AUnit.Format
            ("Current_Background_Mode after Refresh returns Unknown (no TTY)"))); --  @relation(FUNC-STYLE-061)

      --  Background_Detection_Strategy round-trip (OQ-V2-2)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Strategy_To_Cached_Round_Trip'Access,
          AUnit.Format ("Set strategy Cached_With_Auto_Invalidation: Get returns same"))); --  @relation(FUNC-STYLE-061)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Set_Strategy_To_Always_Check_Round_Trip'Access,
          AUnit.Format ("Set strategy Always_Check: Get returns same value"))); --  @relation(FUNC-STYLE-061)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-060: Background_Mode enumeration
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Unknown_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
      --  Structural check: the literal exists and is usable.
      Mode : constant Style.Background_Mode := Style.Unknown;
   begin
      pragma Compile_Time_Error (Mode /= Style.Unknown, "Background_Mode literal Unknown must exist and be usable");
   end Test_Background_Mode_Has_Unknown_Literal;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Dark_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
      Mode : constant Style.Background_Mode := Style.Dark;
   begin
      pragma Compile_Time_Error (Mode /= Style.Dark, "Background_Mode literal Dark must exist and be usable");
   end Test_Background_Mode_Has_Dark_Literal;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Has_Light_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
      Mode : constant Style.Background_Mode := Style.Light;
   begin
      pragma Compile_Time_Error (Mode /= Style.Light, "Background_Mode literal Light must exist and be usable");
   end Test_Background_Mode_Has_Light_Literal;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Unknown_Is_First_Literal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
   begin
      --  Per tech-spec §3.1: enum order places Unknown first so that a
      --  default-initialised Background_Mode value is Unknown — the safest
      --  "not yet probed" value.
      pragma
        Compile_Time_Error
          (Style.Background_Mode'First /= Style.Unknown,
           "Background_Mode'First must be Unknown per tech-spec §3.1 enum ordering");
   end Test_Background_Mode_Unknown_Is_First_Literal;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Literals_Are_Distinct (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
   begin
      pragma
        Compile_Time_Error (Style.Unknown = Style.Dark, "Background_Mode: Unknown and Dark must be distinct literals");
      pragma
        Compile_Time_Error
          (Style.Unknown = Style.Light, "Background_Mode: Unknown and Light must be distinct literals");
      pragma Compile_Time_Error (Style.Dark = Style.Light, "Background_Mode: Dark and Light must be distinct literals");
   end Test_Background_Mode_Literals_Are_Distinct;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Succ_Unknown_Is_Dark (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
   begin
      Assert
        (Style.Background_Mode'Succ (Style.Unknown) = Style.Dark,
         "Background_Mode'Succ (Unknown) must equal Dark (order: Unknown, Dark, Light)");
   end Test_Background_Mode_Succ_Unknown_Is_Dark;

   --  @relation(FUNC-STYLE-060)
   procedure Test_Background_Mode_Succ_Dark_Is_Light (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.1
      pragma Unreferenced (T);
   begin
      Assert
        (Style.Background_Mode'Succ (Style.Dark) = Style.Light,
         "Background_Mode'Succ (Dark) must equal Light (order: Unknown, Dark, Light)");
   end Test_Background_Mode_Succ_Dark_Is_Light;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-063: Current_Background_Mode
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-063)
   procedure Test_Current_Background_Mode_Returns_Background_Mode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.4
      pragma Unreferenced (T);
      --  Structural check: the function is callable and its return value is
      --  one of the three valid literals.
      Mode : constant Style.Background_Mode := Style.Current_Background_Mode;
   begin
      Assert
        (Mode = Style.Unknown or else Mode = Style.Dark or else Mode = Style.Light,
         "Current_Background_Mode must return Unknown, Dark, or Light");
   end Test_Current_Background_Mode_Returns_Background_Mode;

   --  @relation(FUNC-STYLE-063)
   procedure Test_Current_Background_Mode_Is_Unknown_Without_Tty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.4
      pragma Unreferenced (T);
      --  The test environment is not attached to a real TTY.  Detect_Theme
      --  is expected to fail (Success => False) → projected to Unknown.
      --  Refresh_Background_Cache ensures we are not observing a stale entry.
      --  The guard removes the COLORFGBG fallback for this scope.
      Guard : COLORFGBG_Guard;
      pragma Unreferenced (Guard);
   begin
      Style.Refresh_Background_Cache;
      Assert
        (Style.Current_Background_Mode = Style.Unknown,
         "Current_Background_Mode must return Unknown in a non-TTY test environment");
   end Test_Current_Background_Mode_Is_Unknown_Without_Tty;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-061: Refresh_Background_Cache
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-063)
   procedure Test_Environment_Guard_Restores_COLORFGBG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.4
      pragma Unreferenced (T);
      --  Outer guard: whatever COLORFGBG the caller had is restored when
      --  this test ends, whether it passes or fails.
      Outer : COLORFGBG_Guard;
      pragma Unreferenced (Outer);
   begin
      Assert (Set_Env (COLORFGBG_Name, "15;0"), "COLORFGBG must be settable for the test");
      declare
         Inner : COLORFGBG_Guard;
         pragma Unreferenced (Inner);
      begin
         Assert (not Env_Exists (COLORFGBG_Name), "COLORFGBG guard must clear COLORFGBG inside its scope");
      end;
      Assert
        (Get_Env (COLORFGBG_Name) = "15;0",
         "COLORFGBG guard must restore the previous COLORFGBG value on scope exit");
   end Test_Environment_Guard_Restores_COLORFGBG;

   --  @relation(FUNC-STYLE-061)
   procedure Test_Refresh_Background_Cache_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.2
      pragma Unreferenced (T);
   begin
      --  Calling Refresh_Background_Cache must not raise any exception.
      Style.Refresh_Background_Cache;
      Assert (True, "Refresh_Background_Cache completed without exception");
   end Test_Refresh_Background_Cache_Does_Not_Raise;

   --  @relation(FUNC-STYLE-061)
   procedure Test_Current_Background_Mode_After_Refresh_Is_Unknown (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.2
      pragma Unreferenced (T);
      --  After an unconditional cache clear, the next probe in a non-TTY
      --  environment must return Unknown again.  The guard removes the
      --  COLORFGBG fallback for this scope.
      Guard : COLORFGBG_Guard;
      pragma Unreferenced (Guard);
   begin
      Style.Refresh_Background_Cache;
      Assert
        (Style.Current_Background_Mode = Style.Unknown,
         "Current_Background_Mode must return Unknown after Refresh_Background_Cache in non-TTY env");
   end Test_Current_Background_Mode_After_Refresh_Is_Unknown;

   ---------------------------------------------------------------------------
   --  OQ-V2-2: Background_Detection_Strategy round-trip
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-061)
   procedure Test_Set_Strategy_To_Cached_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.2
      pragma Unreferenced (T);
   begin
      Style.Set_Background_Detection_Strategy (Style.Cached_With_Auto_Invalidation);
      Assert
        (Style.Current_Background_Detection_Strategy = Style.Cached_With_Auto_Invalidation,
         "After Set_Background_Detection_Strategy (Cached_With_Auto_Invalidation), "
         & "Current_Background_Detection_Strategy must return Cached_With_Auto_Invalidation");
   end Test_Set_Strategy_To_Cached_Round_Trip;

   --  @relation(FUNC-STYLE-061)
   procedure Test_Set_Strategy_To_Always_Check_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.2
      pragma Unreferenced (T);
   begin
      Style.Set_Background_Detection_Strategy (Style.Always_Check);
      Assert
        (Style.Current_Background_Detection_Strategy = Style.Always_Check,
         "After Set_Background_Detection_Strategy (Always_Check), "
         & "Current_Background_Detection_Strategy must return Always_Check");
      --  Restore default so subsequent tests see Cached_With_Auto_Invalidation.
      Style.Set_Background_Detection_Strategy (Style.Cached_With_Auto_Invalidation);
   end Test_Set_Strategy_To_Always_Check_Round_Trip;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Background_Mode_Test_Access := new Background_Mode_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Background_Mode_Tests;
