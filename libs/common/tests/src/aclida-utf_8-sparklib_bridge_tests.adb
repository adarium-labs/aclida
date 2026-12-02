-------------------------------------------------------------------------------
--  Aclida.UTF_8.SPARKlib_Bridge_Tests - Test Suite of the private SPARKlib bridge
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8.SPARKlib_Bridge;

package body Aclida.UTF_8.SPARKlib_Bridge_Tests is

   use AUnit.Test_Cases.Registration;

   type Bridge_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Bridge_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Bridge_Test_Case);

   procedure Test_Renamed_Predicate_Agrees (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Asserts that the vendored predicate, reached through the bridge, gives
   --  Expected on S, and that Is_Well_Formed agrees with it.
   procedure Assert_Agreement (S : String; Expected : Boolean; Label : String);

   procedure Assert_Agreement (S : String; Expected : Boolean; Label : String) is
      Vendored : constant Boolean :=
        Aclida.UTF_8.SPARKlib_Bridge.SPARKlib_UTF_8.Is_Valid_UTF_8 (S);
   begin
      Assert (Vendored = Expected, Label & ": the vendored predicate must be " & Boolean'Image (Expected));
      Assert
        (Is_Well_Formed (S) = Vendored,
         Label & ": Is_Well_Formed must agree with the vendored predicate");
   end Assert_Agreement;

   procedure Test_Renamed_Predicate_Agrees (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.11 (SPARKlib bridge elaboration; run-time agreement)
      pragma Unreferenced (T);
   begin
      Assert_Agreement ("", True, "empty string");
      Assert_Agreement ("Prints the tree", True, "ASCII");
      Assert_Agreement (String'(Character'Val (16#C3#), Character'Val (16#A9#)), True, "U+00E9, width 2");
      Assert_Agreement
        (String'(Character'Val (16#F4#), Character'Val (16#8F#), Character'Val (16#BF#), Character'Val (16#BF#)),
         True,
         "U+10FFFF, width 4");
      Assert_Agreement (String'(1 => Character'Val (16#80#)), False, "lone continuation octet");
      Assert_Agreement (String'(Character'Val (16#C0#), Character'Val (16#AF#)), False, "overlong form");
      Assert_Agreement
        (String'(Character'Val (16#ED#), Character'Val (16#A0#), Character'Val (16#80#)),
         False,
         "surrogate U+D800");
      Assert_Agreement
        (String'(Character'Val (16#F4#), Character'Val (16#90#), Character'Val (16#80#), Character'Val (16#80#)),
         False,
         "above U+10FFFF");
      Assert_Agreement (String'(Character'Val (16#E2#), Character'Val (16#82#)), False, "truncated sequence");
   end Test_Renamed_Predicate_Agrees;

   overriding
   function Name (T : Bridge_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("SPARKlib bridge: renamed predicate");
   end Name;

   overriding
   procedure Register_Tests (T : in out Bridge_Test_Case) is
   begin
      Register_Routine
        (T, Test_Renamed_Predicate_Agrees'Access, "The vendored predicate agrees with Is_Well_Formed");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Bridge_Test_Case));
      return Result;
   end Suite;

end Aclida.UTF_8.SPARKlib_Bridge_Tests;
