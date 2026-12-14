-------------------------------------------------------------------------------
--  Aclida.UTF_8_WTF8_Steps_Tests - Unit Tests for the WTF-8 step helpers
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.UTF_8_WTF8_Steps;

use AUnit.Test_Cases.Registration;

package body Aclida.UTF_8_WTF8_Steps_Tests is

   type Octet_List is array (Positive range <>) of Natural range 0 .. 255;

   --  The String holding the given octets, with lower bound 1.
   function Octets (List : Octet_List) return String;

   function Octets (List : Octet_List) return String is
      Result : String (1 .. List'Length);
   begin
      for Index in List'Range loop
         Result (Index - List'First + 1) := Character'Val (List (Index));
      end loop;
      return Result;
   end Octets;

   type Steps_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Steps_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Steps_Test_Case);

   procedure Test_Surrogate_Triplet_Outcomes (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Of_Malformed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Step_Width_Of_Malformed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Steps_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("WTF-8 step helpers on malformed octets");
   end Name;

   procedure Register_Tests (T : in out Steps_Test_Case) is
   begin
      Register_Routine
        (T, Test_Surrogate_Triplet_Outcomes'Access, "Is_Surrogate_Triplet rejects each malformed triplet");
      Register_Routine
        (T, Test_Width_Of_Malformed_Octets'Access, "Width is the triplet width or 0 on malformed octets");
      Register_Routine
        (T, Test_Step_Width_Of_Malformed_Octets'Access, "Step_Width is 1 where no step starts");
   end Register_Tests;

   procedure Test_Surrogate_Triplet_Outcomes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: private step helper outcomes on malformed octets, no LLR clause asserts them
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#ED#, 16#A0#, 16#80#]), 0),
         "ED A0 80 at 0 is a surrogate triplet");
      Assert
        (not Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#ED#, 16#A0#]), 0),
         "a two-octet string holds no triplet");
      Assert
        (not Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#ED#, 16#A0#, 16#80#]), 1),
         "a triplet that starts past the end is not one");
      Assert
        (not Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#EE#, 16#A0#, 16#80#]), 0),
         "a lead octet other than ED is not a triplet");
      Assert
        (not Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#ED#, 16#9F#, 16#80#]), 0),
         "a second octet below A0 is not a triplet");
      Assert
        (not Aclida.UTF_8_WTF8_Steps.Is_Surrogate_Triplet (Octets ([16#ED#, 16#A0#, 16#00#]), 0),
         "a third octet outside 80..BF is not a triplet");
   end Test_Surrogate_Triplet_Outcomes;

   procedure Test_Width_Of_Malformed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: private step helper outcomes on malformed octets, no LLR clause asserts them
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.UTF_8_WTF8_Steps.Width (Octets ([16#ED#, 16#A0#, 16#80#]), 0) = 3,
         "a surrogate triplet has width 3");
      Assert
        (Aclida.UTF_8_WTF8_Steps.Width (Octets ([16#ED#, 16#A0#, 16#00#]), 0) = 0,
         "a malformed triplet starts no step: width 0");
   end Test_Width_Of_Malformed_Octets;

   procedure Test_Step_Width_Of_Malformed_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: private step helper outcomes on malformed octets, no LLR clause asserts them
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.UTF_8_WTF8_Steps.Step_Width (Octets ([16#ED#, 16#A0#, 16#00#]), 0) = 1,
         "a lead octet with no step is consumed as one octet");
   end Test_Step_Width_Of_Malformed_Octets;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Steps_Test_Case));
      return Result;
   end Suite;

end Aclida.UTF_8_WTF8_Steps_Tests;
