-------------------------------------------------------------------------------
--  Aclida_Negated_Flag_Tests - the --no-<flag> counterparts (U5b coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Command.Options;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Negated_Flag_Tests is

   package Opts renames Aclida.CLI.Command.Options;

   type Negated_Flag_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Negated_Flag_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Negated_Flag_Test_Case);

   procedure Test_Negated_Long_And_Alias_Forms (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Negated_Form_Needs_A_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Negated_Flag_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Negatable flags: --no- counterparts (U5b)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Negated_Flag_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Negated_Long_And_Alias_Forms'Access, "--no- of the long name and of an alias");
      Register_Routine
        (T, Test_Negated_Form_Needs_A_Long_Name'Access, "a flag with only a short name has no --no- form");
   end Register_Tests;

   procedure Test_Negated_Long_And_Alias_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Opt : Opts.Extended_Option := Opts.Make_Negatable_Flag (Short => 'v', Long => "verbose");
   begin
      Assert (Opts.Matches_Negated (Opt, "no-verbose"), "--no-verbose is the negated form of --verbose");
      Assert (not Opts.Matches_Negated (Opt, "verbose"), "--verbose is the positive form, not the negated one");
      Assert (not Opts.Matches_Negated (Opt, "no-quiet"), "no-quiet names neither the long name nor an alias");

      Opts.Add_Long_Alias (Opt, "loud");
      Assert (Opts.Matches_Negated (Opt, "no-loud"), "--no-loud is the negated form of the alias --loud");
      Assert (not Opts.Matches_Negated (Opt, "no-quiet"), "an alias does not make other spellings negated");
   end Test_Negated_Long_And_Alias_Forms;

   procedure Test_Negated_Form_Needs_A_Long_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.12
      pragma Unreferenced (T);
      Opt : constant Opts.Extended_Option := Opts.Make_Negatable_Flag (Short => 'v');
   begin
      Assert
        (not Opts.Matches_Negated (Opt, "no-v"),
         "a flag declared with only a short name has no --no- counterpart");
   end Test_Negated_Form_Needs_A_Long_Name;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Negated_Flag_Test_Case));
      return Result;
   end Suite;

end Aclida_Negated_Flag_Tests;
