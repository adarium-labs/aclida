-------------------------------------------------------------------------------
--  Aclida_Types_Ingress_Seam_Tests - the length-limit seams of the constrained
--  types, reached through their generic Internal children (U5b coverage)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Fixed_Point.Internal;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Floats.Internal;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Integers.Internal;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Modular.Internal;
with Aclida.Errors;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

package body Aclida_Types_Ingress_Seam_Tests is

   use Aclida.CLI.Types;

   --  The message of the length rule (Aclida.CLI.Ingress.Oversized_Message).
   Oversized : constant String := "argument value exceeds the length limit";

   type Ingress_Seam_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Seam_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Seam_Test_Case);

   ---------------------------------------------------------------------------
   --  Integers
   ---------------------------------------------------------------------------

   type Port_Number is range 0 .. 65_535;

   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Port_Seam is new Port_Args.Internal;

   procedure Test_Integer_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Fixed point
   ---------------------------------------------------------------------------

   type Ratio is delta 0.25 range 0.0 .. 100.0;

   package Ratio_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Ratio);
   package Ratio_Seam is new Ratio_Args.Internal;

   procedure Test_Fixed_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Floats
   ---------------------------------------------------------------------------

   type Gain is digits 6 range 0.0 .. 100.0;

   package Gain_Args is new Aclida.CLI.Types.Constrained.Floats (T => Gain);
   package Gain_Seam is new Gain_Args.Internal;

   procedure Test_Float_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Modular
   ---------------------------------------------------------------------------

   type Byte_Value is mod 256;

   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte_Value);
   package Byte_Seam is new Byte_Args.Internal;

   procedure Test_Modular_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Ingress_Seam_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Constrained types: length-limit seams (Internal children)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ingress_Seam_Test_Case) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Integer_Argument_Limit'Access, "Integer argument: within and over the limit");
      Register_Routine (T, Test_Integer_Option_Limit'Access, "Integer option: within and over the limit");
      Register_Routine
        (T, Test_Integer_Environment_Limit'Access, "Integer environment variable: within and over the limit");
      Register_Routine (T, Test_Fixed_Argument_Limit'Access, "Fixed point argument: within and over the limit");
      Register_Routine (T, Test_Fixed_Option_Limit'Access, "Fixed point option: within and over the limit");
      Register_Routine
        (T, Test_Fixed_Environment_Limit'Access, "Fixed point environment variable: within and over the limit");
      Register_Routine (T, Test_Float_Argument_Limit'Access, "Float argument: within and over the limit");
      Register_Routine (T, Test_Float_Option_Limit'Access, "Float option: within and over the limit");
      Register_Routine
        (T, Test_Float_Environment_Limit'Access, "Float environment variable: within and over the limit");
      Register_Routine (T, Test_Modular_Argument_Limit'Access, "Modular argument: within and over the limit");
      Register_Routine (T, Test_Modular_Option_Limit'Access, "Modular option: within and over the limit");
      Register_Routine
        (T, Test_Modular_Environment_Limit'Access, "Modular environment variable: within and over the limit");
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Integers
   ---------------------------------------------------------------------------

   procedure Test_Integer_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Arg     : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => "port");
      Outcome : Validation_Result;
   begin
      Port_Seam.Add_Value_From_String (Port_Args.Integer_Argument (Arg.all), "42", 2, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 2 octets is within the limit 2");
      Assert (Port_Args.Get_Value (Arg) = 42, "the value 42 is stored");

      Port_Seam.Add_Value_From_String (Port_Args.Integer_Argument (Arg.all), "123", 2, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 3 octets is over the limit 2");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the rule of the length limit is the message of the failure");
      Assert (Port_Args.Get_Value (Arg) = 42, "the rejected value leaves the stored value unchanged");
   end Test_Integer_Argument_Limit;

   procedure Test_Integer_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Opt     : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Outcome : Validation_Result;
   begin
      Port_Seam.Add_Value_From_String (Port_Args.Integer_Option (Opt.all), "8", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Port_Args.Get_Value (Opt) = 8, "the value 8 is stored");

      Port_Seam.Add_Value_From_String (Port_Args.Integer_Option (Opt.all), "80", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Port_Args.Get_Value (Opt) = 8, "the rejected value leaves the stored value unchanged");
   end Test_Integer_Option_Limit;

   procedure Test_Integer_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      Env     : constant Port_Args.Argument_Access := Port_Args.Create_Environment_Variable (Name => "PORT");
      Outcome : Validation_Result;
   begin
      Port_Seam.Add_Value_From_String (Port_Args.Integer_Environment_Variable (Env.all), "7", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Port_Args.Get_Value (Env) = 7, "the value 7 is stored");

      Port_Seam.Add_Value_From_String (Port_Args.Integer_Environment_Variable (Env.all), "77", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Port_Args.Get_Value (Env) = 7, "the rejected value leaves the stored value unchanged");
   end Test_Integer_Environment_Limit;

   ---------------------------------------------------------------------------
   --  Fixed point
   ---------------------------------------------------------------------------

   procedure Test_Fixed_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Arg     : constant Ratio_Args.Argument_Access := Ratio_Args.Create_Argument (Name => "ratio");
      Outcome : Validation_Result;
   begin
      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Argument (Arg.all), "2.5", 3, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 3 octets is within the limit 3");
      Assert (Ratio_Args.Get_Value (Arg) = 2.5, "the value 2.5 is stored");

      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Argument (Arg.all), "12.5", 3, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 4 octets is over the limit 3");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Ratio_Args.Get_Value (Arg) = 2.5, "the rejected value leaves the stored value unchanged");
   end Test_Fixed_Argument_Limit;

   procedure Test_Fixed_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Opt     : constant Ratio_Args.Argument_Access := Ratio_Args.Create_Option (Long_Name => "ratio");
      Outcome : Validation_Result;
   begin
      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Option (Opt.all), "1.5", 3, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 3 octets is within the limit 3");
      Assert (Ratio_Args.Get_Value (Opt) = 1.5, "the value 1.5 is stored");

      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Option (Opt.all), "12.5", 3, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 4 octets is over the limit 3");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Ratio_Args.Get_Value (Opt) = 1.5, "the rejected value leaves the stored value unchanged");
   end Test_Fixed_Option_Limit;

   procedure Test_Fixed_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      Env     : constant Ratio_Args.Argument_Access := Ratio_Args.Create_Environment_Variable (Name => "RATIO");
      Outcome : Validation_Result;
   begin
      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Point_Environment_Variable (Env.all), "4", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Ratio_Args.Get_Value (Env) = 4.0, "the value 4 is stored");

      Ratio_Seam.Add_Value_From_String (Ratio_Args.Fixed_Point_Environment_Variable (Env.all), "40", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Ratio_Args.Get_Value (Env) = 4.0, "the rejected value leaves the stored value unchanged");
   end Test_Fixed_Environment_Limit;

   ---------------------------------------------------------------------------
   --  Floats
   ---------------------------------------------------------------------------

   procedure Test_Float_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Arg     : constant Gain_Args.Argument_Access := Gain_Args.Create_Argument (Name => "gain");
      Outcome : Validation_Result;
   begin
      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Argument (Arg.all), "1.5", 3, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 3 octets is within the limit 3");
      Assert (Gain_Args.Get_Value (Arg) = 1.5, "the value 1.5 is stored");

      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Argument (Arg.all), "15.5", 3, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 4 octets is over the limit 3");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Gain_Args.Get_Value (Arg) = 1.5, "the rejected value leaves the stored value unchanged");
   end Test_Float_Argument_Limit;

   procedure Test_Float_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Opt     : constant Gain_Args.Argument_Access := Gain_Args.Create_Option (Long_Name => "gain");
      Outcome : Validation_Result;
   begin
      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Option (Opt.all), "2.5", 3, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 3 octets is within the limit 3");
      Assert (Gain_Args.Get_Value (Opt) = 2.5, "the value 2.5 is stored");

      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Option (Opt.all), "25.5", 3, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 4 octets is over the limit 3");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Gain_Args.Get_Value (Opt) = 2.5, "the rejected value leaves the stored value unchanged");
   end Test_Float_Option_Limit;

   procedure Test_Float_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      Env     : constant Gain_Args.Argument_Access := Gain_Args.Create_Environment_Variable (Name => "GAIN");
      Outcome : Validation_Result;
   begin
      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Environment_Variable (Env.all), "4", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Gain_Args.Get_Value (Env) = 4.0, "the value 4 is stored");

      Gain_Seam.Add_Value_From_String (Gain_Args.Float_Environment_Variable (Env.all), "40", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Gain_Args.Get_Value (Env) = 4.0, "the rejected value leaves the stored value unchanged");
   end Test_Float_Environment_Limit;

   ---------------------------------------------------------------------------
   --  Modular
   ---------------------------------------------------------------------------

   procedure Test_Modular_Argument_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Arg     : constant Byte_Args.Argument_Access := Byte_Args.Create_Argument (Name => "byte");
      Outcome : Validation_Result;
   begin
      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Argument (Arg.all), "200", 3, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 3 octets is within the limit 3");
      Assert (Byte_Args.Get_Value (Arg) = 200, "the value 200 is stored");

      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Argument (Arg.all), "1200", 3, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 4 octets is over the limit 3");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Byte_Args.Get_Value (Arg) = 200, "the rejected value leaves the stored value unchanged");
   end Test_Modular_Argument_Limit;

   procedure Test_Modular_Option_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Opt     : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => "byte");
      Outcome : Validation_Result;
   begin
      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Option (Opt.all), "9", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Byte_Args.Get_Value (Opt) = 9, "the value 9 is stored");

      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Option (Opt.all), "99", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Byte_Args.Get_Value (Opt) = 9, "the rejected value leaves the stored value unchanged");
   end Test_Modular_Option_Limit;

   procedure Test_Modular_Environment_Limit (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_17_env.36
      pragma Unreferenced (T);
      Env     : constant Byte_Args.Argument_Access := Byte_Args.Create_Environment_Variable (Name => "BYTE");
      Outcome : Validation_Result;
   begin
      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Environment_Variable (Env.all), "5", 1, Outcome);
      Assert (Validation_Results.Is_Success (Outcome), "a value of 1 octet is within the limit 1");
      Assert (Byte_Args.Get_Value (Env) = 5, "the value 5 is stored");

      Byte_Seam.Add_Value_From_String (Byte_Args.Modular_Environment_Variable (Env.all), "55", 1, Outcome);
      Assert (Validation_Results.Is_Failure (Outcome), "a value of 2 octets is over the limit 1");
      Assert
        (Aclida.Errors.Get_Message (Validation_Results.Get_Error (Outcome)) = Oversized,
         "the failure carries the length-rule message");
      Assert (Byte_Args.Get_Value (Env) = 5, "the rejected value leaves the stored value unchanged");
   end Test_Modular_Environment_Limit;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Seam_Test_Case));
      return Result;
   end Suite;

end Aclida_Types_Ingress_Seam_Tests;
