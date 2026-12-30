-------------------------------------------------------------------------------
--  Aclida_Validator_Capacity_Tests - Capacity of Add_Validator (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Assertions;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Strings;
with Aclida.UTF_8;

package body Aclida_Validator_Capacity_Tests is

   package Args renames Aclida.CLI.Arguments;

   type Port is range 1 .. 65_535;
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port);

   type Byte is mod 256;
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   type Ratio is digits 6 range 0.0 .. 1.5;
   package Ratio_Args is new Aclida.CLI.Types.Constrained.Floats (T => Ratio);

   type Money is delta 0.01 range 0.0 .. 100.0;
   for Money'Small use 0.01;
   package Money_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Money);

   type Format is (Json, Yaml, Plain_Text);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Format);

   package Text_Args is new Aclida.CLI.Types.Constrained.Strings;

   function Port_Ok (Value : Port) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Port_Ok;

   function Byte_Ok (Value : Byte) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Byte_Ok;

   function Ratio_Ok (Value : Ratio) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Ratio_Ok;

   function Money_Ok (Value : Money) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Money_Ok;

   function Format_Ok (Value : Format) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Format_Ok;

   function Text_Ok (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Text_Ok;

   function Count (Arg : Args.Argument_Access) return Natural
   is (Args.Get_Type_Info (Arg.all).Validator_Count);

   procedure Add_Port (Arg : Args.Argument_Access) is
   begin
      Port_Args.Add_Validator (Arg, Port_Ok'Access);
   end Add_Port;

   procedure Add_Byte (Arg : Args.Argument_Access) is
   begin
      Byte_Args.Add_Validator (Arg, Byte_Ok'Access);
   end Add_Byte;

   procedure Add_Ratio (Arg : Args.Argument_Access) is
   begin
      Ratio_Args.Add_Validator (Arg, Ratio_Ok'Access);
   end Add_Ratio;

   procedure Add_Money (Arg : Args.Argument_Access) is
   begin
      Money_Args.Add_Validator (Arg, Money_Ok'Access);
   end Add_Money;

   procedure Add_Format (Arg : Args.Argument_Access) is
   begin
      Format_Args.Add_Validator (Arg, Format_Ok'Access);
   end Add_Format;

   procedure Add_Text (Arg : Args.Argument_Access) is
   begin
      Text_Args.Add_Validator (Arg, Text_Ok'Access);
   end Add_Text;

   function Create_Port return Args.Argument_Access
   is (Port_Args.Create_Option (Long_Name => "port"));

   function Create_Byte return Args.Argument_Access
   is (Byte_Args.Create_Option (Long_Name => "byte"));

   function Create_Ratio return Args.Argument_Access
   is (Ratio_Args.Create_Option (Long_Name => "ratio"));

   function Create_Money return Args.Argument_Access
   is (Money_Args.Create_Option (Long_Name => "money"));

   function Create_Format return Args.Argument_Access
   is (Format_Args.Create_Option (Long_Name => "format"));

   function Create_Text return Args.Argument_Access
   is (Text_Args.Create_Option (Long_Name => "text"));

   --  Fill an option of one instantiation up to Max_Validators, then call Add once more.
   generic
      with function Create return Args.Argument_Access;
      with procedure Add (Arg : Args.Argument_Access);
   procedure Check_Capacity (Name : String);

   procedure Check_Capacity (Name : String) is
      Arg : constant Args.Argument_Access := Create;
   begin
      for I in 1 .. Aclida.CLI.Types.Max_Validators loop
         Add (Arg);
         Assert (Count (Arg) = I, Name & ": each validator below the bound adds exactly one");
      end loop;
      Assert
        (not (Count (Arg) < Aclida.CLI.Types.Max_Validators), Name & ": the validator list is full before the call");
      begin
         Add (Arg);
         Assert (False, Name & ": a validator past Max_Validators must fail the precondition");
      exception
         when Ada.Assertions.Assertion_Error =>
            null;
      end;
      Assert (Count (Arg) = Aclida.CLI.Types.Max_Validators, Name & ": a refused validator changes no count");
   end Check_Capacity;

   procedure Check_Port is new Check_Capacity (Create_Port, Add_Port);
   procedure Check_Byte is new Check_Capacity (Create_Byte, Add_Byte);
   procedure Check_Ratio is new Check_Capacity (Create_Ratio, Add_Ratio);
   procedure Check_Money is new Check_Capacity (Create_Money, Add_Money);
   procedure Check_Format is new Check_Capacity (Create_Format, Add_Format);
   procedure Check_Text is new Check_Capacity (Create_Text, Add_Text);

   type Capacity_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Capacity_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Capacity_Test);

   overriding
   function Name (T : Capacity_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Capacity of Add_Validator");
   end Name;

   procedure Test_Refuses_At_Capacity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.41, llr_9_val.44
      pragma Unreferenced (T);
   begin
      Check_Port ("integers");
      Check_Byte ("modular");
      Check_Ratio ("floats");
      Check_Money ("fixed point");
      Check_Format ("enumerations");
      Check_Text ("strings");
   end Test_Refuses_At_Capacity;

   --  One validator below the bound on a handle adds exactly one.
   procedure Check_One_More
     (Name : String; Arg : Args.Argument_Access; Add : not null access procedure (Arg : Args.Argument_Access))
   is
      Before : constant Natural := Count (Arg);
   begin
      Add (Arg);
      Assert (Count (Arg) = Before + 1, Name & ": a validator below the bound adds exactly one");
   end Check_One_More;

   procedure Test_Positional_And_Environment_Handles (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.44
      pragma Unreferenced (T);
   begin
      Check_One_More ("integers argument", Port_Args.Create_Argument (Name => "port"), Add_Port'Access);
      Check_One_More ("integers variable", Port_Args.Create_Environment_Variable (Name => "PORT"), Add_Port'Access);
      Check_One_More ("modular argument", Byte_Args.Create_Argument (Name => "byte"), Add_Byte'Access);
      Check_One_More ("modular variable", Byte_Args.Create_Environment_Variable (Name => "BYTE"), Add_Byte'Access);
      Check_One_More ("floats argument", Ratio_Args.Create_Argument (Name => "ratio"), Add_Ratio'Access);
      Check_One_More ("floats variable", Ratio_Args.Create_Environment_Variable (Name => "RATIO"), Add_Ratio'Access);
      Check_One_More ("fixed point argument", Money_Args.Create_Argument (Name => "money"), Add_Money'Access);
      Check_One_More
        ("fixed point variable", Money_Args.Create_Environment_Variable (Name => "MONEY"), Add_Money'Access);
      Check_One_More ("enumerations argument", Format_Args.Create_Argument (Name => "format"), Add_Format'Access);
      Check_One_More
        ("enumerations variable", Format_Args.Create_Environment_Variable (Name => "FORMAT"), Add_Format'Access);
      Check_One_More ("strings argument", Text_Args.Create_Argument (Name => "text"), Add_Text'Access);
      Check_One_More ("strings variable", Text_Args.Create_Environment_Variable (Name => "TEXT"), Add_Text'Access);
   end Test_Positional_And_Environment_Handles;

   procedure Test_Foreign_Handle_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.42
      pragma Unreferenced (T);
      Text : constant Args.Argument_Access := Create_Text;
   begin
      Add_Text (Text);
      Add_Port (Text);
      Assert (Count (Text) = 1, "a handle of another instantiation keeps its validator count");
   end Test_Foreign_Handle_Unchanged;

   overriding
   procedure Register_Tests (T : in out Capacity_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine
        (T, (Test_Refuses_At_Capacity'Access, AUnit.Format ("every Add_Validator refuses a call at its bound")));
      Add_Routine
        (T,
         (Test_Positional_And_Environment_Handles'Access,
          AUnit.Format ("Add_Validator adds one on an argument and an environment variable")));
      Add_Routine
        (T, (Test_Foreign_Handle_Unchanged'Access, AUnit.Format ("a foreign handle keeps its validator count")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Capacity_Test));
      return Result;
   end Suite;

end Aclida_Validator_Capacity_Tests;
