-------------------------------------------------------------------------------
--  Aclida.UTF_8_Storage_Tests - Unit Tests for Aclida.UTF_8_Storage
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8_Storage;

package body Aclida.UTF_8_Storage_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida.UTF_8_Storage;

   type Storage_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Storage_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Storage_Test_Case);

   procedure Test_Default_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Append (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Equality (T : in out AUnit.Test_Cases.Test_Case'Class);

   function Name (T : Storage_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("UTF-8 stored text");
   end Name;

   procedure Register_Tests (T : in out Storage_Test_Case) is
   begin
      Register_Routine (T, Test_Default_Is_Empty'Access, "A default stored text is empty");
      Register_Routine (T, Test_Round_Trip'Access, "Value returns the stored octets with lower bound 1");
      Register_Routine (T, Test_Append'Access, "Append adds the octets at the end");
      Register_Routine (T, Test_Equality'Access, "Equality compares the stored octets");
   end Register_Tests;

   procedure Test_Equality (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored-text invariant and Result'First, proof-verified)
      pragma Unreferenced (T);
      Caf    : constant Stored_String := To_Stored ("Café");
      Same   : constant Stored_String := To_Stored ("Café");
      Other  : constant Stored_String := To_Stored ("Cafe");
      Longer : constant Stored_String := To_Stored ("Café!");
   begin
      Assert (Caf = Same, "stored texts with the same octets are equal");
      Assert (not (Caf = Other), "stored texts that differ in one octet are not equal");
      Assert (not (Caf = Longer), "a stored text is not equal to a longer one");
      Assert (Caf = Caf, "a stored text is equal to itself");
   end Test_Equality;

   procedure Test_Default_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored-text invariant and Result'First, proof-verified)
      pragma Unreferenced (T);
      Item : Stored_String;
   begin
      Assert (Length (Item) = 0, "a default stored text has no octet");
      Assert (Value (Item) = "", "a default stored text reads as the empty string");
   end Test_Default_Is_Empty;

   procedure Test_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored-text invariant and Result'First, proof-verified)
      pragma Unreferenced (T);
      Line : constant String := "ab" & "é→日本" & "cd";
      Item : constant Stored_String := To_Stored (Line (3 .. 13));
   begin
      Assert (Length (Item) = 11, "11 octets are stored");
      Assert (Value (Item) = "é→日本", "the octets are kept");
      Assert (Value (Item)'First = 1, "the result starts at 1, not at the slice bound 3");
   end Test_Round_Trip;

   procedure Test_Append (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_39_nfr_backlog.12 (stored-text invariant and Result'First, proof-verified)
      pragma Unreferenced (T);
      Item : Stored_String := To_Stored ("Caf");
   begin
      Append (Item, "é");
      Append (Item, "");
      Append (Item, " 日本");
      Assert (Value (Item) = "Café 日本", "the appended octets follow the stored ones");
      Assert (Length (Item) = 3 + 2 + 1 + 6, "the length counts octets");
   end Test_Append;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Storage_Test_Case));
      return Result;
   end Suite;

end Aclida.UTF_8_Storage_Tests;
