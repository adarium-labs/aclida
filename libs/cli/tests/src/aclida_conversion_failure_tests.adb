-------------------------------------------------------------------------------
--  Aclida_Conversion_Failure_Tests - Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Containers;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.CLI.Arguments;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with String_Types;     use String_Types;
with Aclida_Value_Support;

package body Aclida_Conversion_Failure_Tests is

   package Args renames Aclida.CLI.Arguments;

   use type Ada.Containers.Count_Type;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Small_Integer is range 0 .. 10;
   type Small_Modular is mod 16;
   type Small_Float is digits 6 range 0.0 .. 10.0;
   type Small_Fixed is delta 0.125 range 0.0 .. 10.0;

   package Integer_Args is new Aclida.CLI.Types.Constrained.Integers (T => Small_Integer);
   package Modular_Args is new Aclida.CLI.Types.Constrained.Modular (T => Small_Modular);
   package Float_Args is new Aclida.CLI.Types.Constrained.Floats (T => Small_Float);
   package Fixed_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Small_Fixed);

   --  A rejected text returns a message and leaves the argument empty; an
   --  accepted text returns none.
   procedure Check_Kind
     (Label      : String;
      Instance   : Args.Argument_Access;
      Valid      : String;
      Not_Number : String;
      Too_Big    : String;
      Too_Small  : String)
   is
      procedure Rejected (Text : String; What : String) is
      begin
         Assert
           (Aclida_Value_Support.Rejection_Message (Instance, +Text) /= "",
            Label & ": " & What & " '" & Text & "' is rejected");
      end Rejected;
   begin
      Rejected (Not_Number, "a text that is not a number");
      Rejected (Too_Big, "a value above the range");
      Rejected (Too_Small, "a value below the range");
      Assert
        (Args.String_Type_Vectors.Length (Args.Get_Values (Instance)) = 0,
         Label & ": a rejection leaves the argument unchanged");
      Assert (Aclida_Value_Support.Rejection_Message (Instance, +Valid) = "", Label & ": '" & Valid & "' is accepted");
   end Check_Kind;

   generic
      with function New_Argument return Args.Argument_Access;
      with function New_Option return Args.Argument_Access;
      with function New_Environment return Args.Argument_Access;
      Valid : String;
      Too_Big : String;
      Too_Small : String;
   procedure Check_Family (Family : String);

   procedure Check_Family (Family : String) is
   begin
      Check_Kind (Family & " argument", New_Argument, Valid, "abc", Too_Big, Too_Small);
      Check_Kind (Family & " option", New_Option, Valid, "abc", Too_Big, Too_Small);
      Check_Kind (Family & " environment variable", New_Environment, Valid, "abc", Too_Big, Too_Small);
   end Check_Family;

   function Integer_Argument return Args.Argument_Access
   is (Integer_Args.Create_Argument (Name => +"n"));
   function Integer_Option return Args.Argument_Access
   is (Integer_Args.Create_Option (Long_Name => +"n"));
   function Integer_Environment return Args.Argument_Access
   is (Integer_Args.Create_Environment_Variable (Name => +"N"));

   function Modular_Argument return Args.Argument_Access
   is (Modular_Args.Create_Argument (Name => +"n"));
   function Modular_Option return Args.Argument_Access
   is (Modular_Args.Create_Option (Long_Name => +"n"));
   function Modular_Environment return Args.Argument_Access
   is (Modular_Args.Create_Environment_Variable (Name => +"N"));

   function Float_Argument return Args.Argument_Access
   is (Float_Args.Create_Argument (Name => +"n"));
   function Float_Option return Args.Argument_Access
   is (Float_Args.Create_Option (Long_Name => +"n"));
   function Float_Environment return Args.Argument_Access
   is (Float_Args.Create_Environment_Variable (Name => +"N"));

   function Fixed_Argument return Args.Argument_Access
   is (Fixed_Args.Create_Argument (Name => +"n"));
   function Fixed_Option return Args.Argument_Access
   is (Fixed_Args.Create_Option (Long_Name => +"n"));
   function Fixed_Environment return Args.Argument_Access
   is (Fixed_Args.Create_Environment_Variable (Name => +"N"));

   procedure Check_Integers is new
     Check_Family (Integer_Argument, Integer_Option, Integer_Environment, "5", "11", "-1");
   procedure Check_Modulars is new
     Check_Family (Modular_Argument, Modular_Option, Modular_Environment, "5", "16", "-1");
   procedure Check_Floats is new Check_Family (Float_Argument, Float_Option, Float_Environment, "5.0", "11.0", "-1.0");
   procedure Check_Fixed_Points is new
     Check_Family (Fixed_Argument, Fixed_Option, Fixed_Environment, "5.0", "11.0", "-1.0");

   type Failure_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Failure_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Failure_Test_Case);

   overriding
   function Name (T : Failure_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Value conversion failure branches (ADR-0041)");
   end Name;

   procedure Test_Integers (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32
      pragma Unreferenced (T);
   begin
      Check_Integers ("integer");
   end Test_Integers;

   procedure Test_Modulars (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32
      pragma Unreferenced (T);
   begin
      Check_Modulars ("modular");
   end Test_Modulars;

   procedure Test_Floats (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32
      pragma Unreferenced (T);
   begin
      Check_Floats ("float");
   end Test_Floats;

   procedure Test_Fixed_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.32
      pragma Unreferenced (T);
   begin
      Check_Fixed_Points ("fixed-point");
   end Test_Fixed_Points;

   overriding
   procedure Register_Tests (T : in out Failure_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Integers'Access, "integer: every argument kind returns the failure");
      Register_Routine (T, Test_Modulars'Access, "modular: every argument kind returns the failure");
      Register_Routine (T, Test_Floats'Access, "float: every argument kind returns the failure");
      Register_Routine (T, Test_Fixed_Points'Access, "fixed-point: every argument kind returns the failure");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Failure_Test_Case));
      return Result;
   end Suite;

end Aclida_Conversion_Failure_Tests;
