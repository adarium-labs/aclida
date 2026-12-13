-------------------------------------------------------------------------------
--  Aclida_Typed_Ingress_Limit_Tests - typed values above the ingress length limit (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Fixed_Point.Internal;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Floats.Internal;
with Aclida.CLI.Types.Constrained.Floats.Ingress_Access;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Integers.Internal;
with Aclida.CLI.Types.Constrained.Integers.Ingress_Access;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Modular.Internal;
with Aclida.CLI.Arguments.Ingress_Access;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms.Ingress_Access;
with Aclida.CLI.Types.Constrained.Strings.Ingress_Access;
with Aclida.Errors;
with Aclida_UTF8_Test_Text; use Aclida_UTF8_Test_Text;
with String_Types;          use String_Types;

package body Aclida_Typed_Ingress_Limit_Tests is

   type Currency is delta 0.25 range 0.00 .. 999_999.75;
   type Percentage is digits 4 range 0.0 .. 100.0;
   type Port_Number is range 0 .. 65_535;
   type Byte is mod 256;

   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port_Number);
   package Pct_Args is new Aclida.CLI.Types.Constrained.Floats (T => Percentage);
   package Money_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Currency);
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   --  The Limit overloads are reached through the FRAMEWORK-INTERNAL child of each instance.
   package Port_Int is new Port_Args.Internal;
   package Pct_Int is new Pct_Args.Internal;
   package Money_Int is new Money_Args.Internal;
   package Byte_Int is new Byte_Args.Internal;

   type Port_Env_Access is access all Port_Args.Integer_Environment_Variable'Class;
   type Pct_Env_Access is access all Pct_Args.Float_Environment_Variable'Class;
   type Money_Env_Access is access all Money_Args.Fixed_Point_Environment_Variable'Class;
   type Byte_Env_Access is access all Byte_Args.Modular_Environment_Variable'Class;

   type Typed_Limit_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Typed_Limit_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Typed_Limit_Test_Case);

   procedure Test_Integer_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Point_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Store_Ingress_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boolean_Form_Store_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Env_Store_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Store_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Boolean_Form_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class);

   use AUnit.Test_Cases.Registration;

   overriding
   function Name (T : Typed_Limit_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Typed values above the ingress length limit");
   end Name;

   overriding
   procedure Register_Tests (T : in out Typed_Limit_Test_Case) is
   begin
      Register_Routine (T, Test_Integer_Oversized_Rejected'Access, "Integer: oversized value at the ingress limit");
      Register_Routine (T, Test_Float_Oversized_Rejected'Access, "Float: oversized value at the ingress limit");
      Register_Routine
        (T, Test_Fixed_Point_Oversized_Rejected'Access, "Fixed_Point: oversized value at the ingress limit");
      Register_Routine (T, Test_Modular_Oversized_Rejected'Access, "Modular: oversized value at the ingress limit");
      Register_Routine
        (T,
         Test_Store_Ingress_Boundary'Access,
         "Store_Ingress: a text at the limit is kept, one octet above is refused");
      Register_Routine
        (T,
         Test_Boolean_Form_Store_Boundary'Access,
         "Boolean form: a form at the limit is stored, one octet above is refused, the first value kept");
      Register_Routine
        (T,
         Test_String_Env_Store_Boundary'Access,
         "String environment: a text at the limit is stored, one octet above is refused, the first value kept");
      Register_Routine
        (T,
         Test_Integer_Store_Length_Boundary'Access,
         "Integer ingress: a text above the injected limit is refused for each kind, the others are stored");
      Register_Routine
        (T,
         Test_Integer_Text_Length_Boundary'Access,
         "Integer String_Type ingress: a text at the limit is stored, one above is refused unchanged, for each kind");
      Register_Routine
        (T,
         Test_Float_Text_Length_Boundary'Access,
         "Float String_Type ingress: a text at the limit is stored, one above is refused unchanged, for each kind");
      Register_Routine
        (T,
         Test_Boolean_Form_Text_Length_Boundary'Access,
         "Boolean form String_Type ingress: a form at the limit is stored, one above is refused unchanged");
   end Register_Tests;

   --  The rejection is the ingress message, and the value is not stored.
   procedure Assert_Rejected (Outcome : Aclida.CLI.Types.Validation_Result; Where : String) is
   begin
      Assert
        (Aclida.CLI.Types.Validation_Results.Is_Failure (Outcome), Where & ": a value above the limit is rejected");
      Assert
        ((Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome)))
         = "argument value exceeds the length limit",
         Where & ": the rejection is the ingress message");
   end Assert_Rejected;

   procedure Assert_Accepted (Outcome : Aclida.CLI.Types.Validation_Result; Where : String) is
   begin
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), Where & ": a value at the limit is accepted");
   end Assert_Accepted;

   procedure Test_Integer_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61, llr_17_env.36
      pragma Unreferenced (T);
      Arg_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => "count");
      Opt_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "count");
      Env_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Environment_Variable (Name => "COUNT");
      Arg     : constant Port_Args.Integer_Argument_Access := Port_Args.Integer_Argument_Access (Arg_Ref);
      Opt     : constant Port_Args.Integer_Option_Access := Port_Args.Integer_Option_Access (Opt_Ref);
      Env     : constant Port_Env_Access := Port_Env_Access (Env_Ref);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Port_Int.Add_Value_From_String (Port_Args.Integer_Argument (Arg.all), "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer argument");
      Assert (Port_Args.Value_Count (Arg_Ref) = 0, "integer argument: a rejected value is not stored");
      Port_Int.Add_Value_From_String (Port_Args.Integer_Argument (Arg.all), "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer argument");

      Port_Int.Add_Value_From_String (Port_Args.Integer_Option (Opt.all), "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer option");
      Assert (Port_Args.Value_Count (Opt_Ref) = 0, "integer option: a rejected value is not stored");
      Port_Int.Add_Value_From_String (Port_Args.Integer_Option (Opt.all), "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer option");

      Port_Int.Add_Value_From_String (Port_Args.Integer_Environment_Variable (Env.all), "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer environment variable");
      Port_Int.Add_Value_From_String (Port_Args.Integer_Environment_Variable (Env.all), "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer environment variable");
   end Test_Integer_Oversized_Rejected;

   procedure Test_Float_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61, llr_17_env.36
      pragma Unreferenced (T);
      Arg_Ref : constant Pct_Args.Argument_Access := Pct_Args.Create_Argument (Name => To_String_Type ("share"));
      Opt_Ref : constant Pct_Args.Argument_Access := Pct_Args.Create_Option (Long_Name => To_String_Type ("share"));
      Env_Ref : constant Pct_Args.Argument_Access :=
        Pct_Args.Create_Environment_Variable (Name => To_String_Type ("SHARE"));
      Arg     : constant Pct_Args.Float_Argument_Access := Pct_Args.Float_Argument_Access (Arg_Ref);
      Opt     : constant Pct_Args.Float_Option_Access := Pct_Args.Float_Option_Access (Opt_Ref);
      Env     : constant Pct_Env_Access := Pct_Env_Access (Env_Ref);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Pct_Int.Add_Value_From_String (Pct_Args.Float_Argument (Arg.all), To_String_Type ("50"), 1, Outcome);
      Assert_Rejected (Outcome, "float argument");
      Assert (Pct_Args.Value_Count (Arg_Ref) = 0, "float argument: a rejected value is not stored");
      Pct_Int.Add_Value_From_String (Pct_Args.Float_Argument (Arg.all), To_String_Type ("50"), 2, Outcome);
      Assert_Accepted (Outcome, "float argument");

      Pct_Int.Add_Value_From_String (Pct_Args.Float_Option (Opt.all), To_String_Type ("50"), 1, Outcome);
      Assert_Rejected (Outcome, "float option");
      Assert (Pct_Args.Value_Count (Opt_Ref) = 0, "float option: a rejected value is not stored");
      Pct_Int.Add_Value_From_String (Pct_Args.Float_Option (Opt.all), To_String_Type ("50"), 2, Outcome);
      Assert_Accepted (Outcome, "float option");

      Pct_Int.Add_Value_From_String (Pct_Args.Float_Environment_Variable (Env.all), To_String_Type ("50"), 1, Outcome);
      Assert_Rejected (Outcome, "float environment variable");
      Pct_Int.Add_Value_From_String (Pct_Args.Float_Environment_Variable (Env.all), To_String_Type ("50"), 2, Outcome);
      Assert_Accepted (Outcome, "float environment variable");
   end Test_Float_Oversized_Rejected;

   procedure Test_Fixed_Point_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61, llr_17_env.36
      pragma Unreferenced (T);
      Arg_Ref : constant Money_Args.Argument_Access := Money_Args.Create_Argument (Name => To_String_Type ("price"));
      Opt_Ref : constant Money_Args.Argument_Access := Money_Args.Create_Option (Long_Name => To_String_Type ("price"));
      Env_Ref : constant Money_Args.Argument_Access :=
        Money_Args.Create_Environment_Variable (Name => To_String_Type ("PRICE"));
      Arg     : constant Money_Args.Fixed_Argument_Access := Money_Args.Fixed_Argument_Access (Arg_Ref);
      Opt     : constant Money_Args.Fixed_Option_Access := Money_Args.Fixed_Option_Access (Opt_Ref);
      Env     : constant Money_Env_Access := Money_Env_Access (Env_Ref);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Money_Int.Add_Value_From_String (Money_Args.Fixed_Argument (Arg.all), To_String_Type ("12.50"), 4, Outcome);
      Assert_Rejected (Outcome, "fixed-point argument");
      Assert (Money_Args.Value_Count (Arg_Ref) = 0, "fixed-point argument: a rejected value is not stored");
      Money_Int.Add_Value_From_String (Money_Args.Fixed_Argument (Arg.all), To_String_Type ("12.50"), 5, Outcome);
      Assert_Accepted (Outcome, "fixed-point argument");

      Money_Int.Add_Value_From_String (Money_Args.Fixed_Option (Opt.all), To_String_Type ("12.50"), 4, Outcome);
      Assert_Rejected (Outcome, "fixed-point option");
      Assert (Money_Args.Value_Count (Opt_Ref) = 0, "fixed-point option: a rejected value is not stored");
      Money_Int.Add_Value_From_String (Money_Args.Fixed_Option (Opt.all), To_String_Type ("12.50"), 5, Outcome);
      Assert_Accepted (Outcome, "fixed-point option");

      Money_Int.Add_Value_From_String
        (Money_Args.Fixed_Point_Environment_Variable (Env.all), To_String_Type ("12.50"), 4, Outcome);
      Assert_Rejected (Outcome, "fixed-point environment variable");
      Money_Int.Add_Value_From_String
        (Money_Args.Fixed_Point_Environment_Variable (Env.all), To_String_Type ("12.50"), 5, Outcome);
      Assert_Accepted (Outcome, "fixed-point environment variable");
   end Test_Fixed_Point_Oversized_Rejected;

   procedure Test_Modular_Oversized_Rejected (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61, llr_17_env.36
      pragma Unreferenced (T);
      Arg_Ref : constant Byte_Args.Argument_Access := Byte_Args.Create_Argument (Name => "level");
      Opt_Ref : constant Byte_Args.Argument_Access := Byte_Args.Create_Option (Long_Name => "level");
      Env_Ref : constant Byte_Args.Argument_Access := Byte_Args.Create_Environment_Variable (Name => "LEVEL");
      Arg     : constant Byte_Args.Modular_Argument_Access := Byte_Args.Modular_Argument_Access (Arg_Ref);
      Opt     : constant Byte_Args.Modular_Option_Access := Byte_Args.Modular_Option_Access (Opt_Ref);
      Env     : constant Byte_Env_Access := Byte_Env_Access (Env_Ref);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Argument (Arg.all), "77", 1, Outcome);
      Assert_Rejected (Outcome, "modular argument");
      Assert (Byte_Args.Value_Count (Arg_Ref) = 0, "modular argument: a rejected value is not stored");
      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Argument (Arg.all), "7", 1, Outcome);
      Assert_Accepted (Outcome, "modular argument");

      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Option (Opt.all), "77", 1, Outcome);
      Assert_Rejected (Outcome, "modular option");
      Assert (Byte_Args.Value_Count (Opt_Ref) = 0, "modular option: a rejected value is not stored");
      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Option (Opt.all), "7", 1, Outcome);
      Assert_Accepted (Outcome, "modular option");

      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Environment_Variable (Env.all), "77", 1, Outcome);
      Assert_Rejected (Outcome, "modular environment variable");
      Byte_Int.Add_Value_From_String (Byte_Args.Modular_Environment_Variable (Env.all), "7", 1, Outcome);
      Assert_Accepted (Outcome, "modular environment variable");
   end Test_Modular_Oversized_Rejected;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------
   --  Store_Ingress refuses a text above the octet limit it is given and keeps one at the limit: the boundary is
   --  exercised with small texts, no large allocation (llr_8_parse.61).
   procedure Test_Store_Ingress_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.CLI.Arguments.Ingress_Access.Accepted ("abcd", 4), "a text of 4 octets is accepted at the limit 4");
      Assert
        (not Aclida.CLI.Arguments.Ingress_Access.Accepted ("abcde", 4),
         "a text of 5 octets is refused above the limit 4");
      Assert (Aclida.CLI.Arguments.Ingress_Access.Accepted ("abc", 3), "a text of 3 octets is accepted at the limit 3");
      Assert
        (not Aclida.CLI.Arguments.Ingress_Access.Accepted ("abcd", 3),
         "a text of 4 octets is refused above the limit 3");
   end Test_Store_Ingress_Boundary;

   --  The argument of the boolean-form boundary test: a library-level object, since its access is kept by the aliases.
   Boolean_Form_Argument : aliased Aclida.CLI.Arguments.Argument;

   --  The boolean form instance is library level too: its ingress hands out access values to library-level types.
   package Bool_Enums renames Aclida.CLI.Types.Constrained.Booleans.Bool_Enums;
   package Bool_Forms is new Bool_Enums.Boolean_Forms (False_Value => False, True_Value => True);
   package Bool_Store is new Bool_Forms.Ingress_Access;

   package Str_Args is new Aclida.CLI.Types.Constrained.Strings;
   package Str_Store is new Str_Args.Ingress_Access;

   --  A recognised boolean form above the limit is refused on its length, before anything is stored: "abcde" at the
   --  limit 4 gets the ingress message and the first value stays; "abcd" at 4 is stored with its own raw octets.
   procedure Test_Boolean_Form_Store_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Bool_Enums.Add_Alias_For (Boolean_Form_Argument'Access, True, To_String_Type ("abcd"));
      Bool_Enums.Add_Alias_For (Boolean_Form_Argument'Access, True, To_String_Type ("abcde"));
      Bool_Store.Store (Boolean_Form_Argument, To_String_Type ("abcd"), "ABCD", 4, Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "a form of 4 octets is accepted at the limit 4");
      Bool_Store.Store (Boolean_Form_Argument, To_String_Type ("abcde"), "ABCDE", 4, Outcome);
      Assert
        (not Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "a form of 5 octets is refused above the limit 4");
      Assert
        (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome))
         = "argument value exceeds the length limit",
         "the refusal is the ingress length message");
      declare
         Raws : constant Aclida.CLI.Native_Vectors.Vector :=
           Aclida.CLI.Arguments.Get_Raw_Values (Boolean_Form_Argument'Access);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 1, "one stored value after the refusal");
         Assert (Aclida.CLI.Native_Vectors.Element (Raws, 1) = "ABCD", "the first raw value is kept");
      end;
   end Test_Boolean_Form_Store_Boundary;

   --  An environment text above the limit is refused on its length, before anything is stored: "abcde" at the limit
   --  4 gets the ingress message and the first value stays; "abcd" at 4 is stored with its raw octets.
   procedure Test_String_Env_Store_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Env     : constant Aclida.CLI.Arguments.Argument_Access :=
        Str_Args.Create_Environment_Variable (Name => To_String_Type ("ACLIDA_STR_BOUND"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Str_Store.Store (Env.all, To_String_Type ("abcd"), "abcd", 4, Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "a text of 4 octets is accepted at the limit 4");
      Str_Store.Store (Env.all, To_String_Type ("abcde"), "abcde", 4, Outcome);
      Assert
        (not Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "a text of 5 octets is refused above the limit 4");
      Assert
        (Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (Outcome))
         = "argument value exceeds the length limit",
         "the refusal is the ingress length message");
      declare
         Raws : constant Aclida.CLI.Native_Vectors.Vector := Aclida.CLI.Arguments.Get_Raw_Values (Env);
      begin
         Assert (Natural (Aclida.CLI.Native_Vectors.Length (Raws)) = 1, "one stored value after the refusal");
         Assert (Aclida.CLI.Native_Vectors.Element (Raws, 1) = "abcd", "the first raw value is kept");
      end;
   end Test_String_Env_Store_Boundary;

   package Port_Ingress is new Port_Args.Ingress_Access;
   package Pct_Ingress is new Pct_Args.Ingress_Access;

   --  The length refusal of the private Add_Raw of each integer kind: "12345" above the limit 4 is refused and stored
   --  nowhere, "8080" at the limit is stored.
   procedure Test_Integer_Store_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.61
      pragma Unreferenced (T);
      Arg_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => "count");
      Opt_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "count");
      Env_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Environment_Variable (Name => "COUNT");
      Arg     : constant Port_Args.Integer_Argument_Access := Port_Args.Integer_Argument_Access (Arg_Ref);
      Opt     : constant Port_Args.Integer_Option_Access := Port_Args.Integer_Option_Access (Opt_Ref);
      Env     : constant Port_Env_Access := Port_Env_Access (Env_Ref);
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Port_Ingress.Store (Port_Args.Integer_Argument (Arg.all), "12345", "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer argument");
      Assert (Port_Args.Value_Count (Arg_Ref) = 0, "integer argument: a refused text is not stored");
      Port_Ingress.Store (Port_Args.Integer_Argument (Arg.all), "8080", "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer argument");

      Port_Ingress.Store (Port_Args.Integer_Option (Opt.all), "12345", "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer option");
      Assert (Port_Args.Value_Count (Opt_Ref) = 0, "integer option: a refused text is not stored");
      Port_Ingress.Store (Port_Args.Integer_Option (Opt.all), "8080", "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer option");

      Port_Ingress.Store (Port_Args.Integer_Environment_Variable (Env.all), "12345", "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer environment variable");
      Port_Ingress.Store (Port_Args.Integer_Environment_Variable (Env.all), "8080", "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer environment variable");
   end Test_Integer_Store_Length_Boundary;

   --  The length refusal of the String_Type ingress of each integer kind, before the text is converted: "12345" above
   --  the limit 4 is refused and stored nowhere, "8080" at the limit is stored, through the text and raw-octets forms.
   procedure Test_Integer_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: seam test of the injectable ingress length limit (coverage ratchet, A-U5a-9)
      pragma Unreferenced (T);
      Arg_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Argument (Name => "count");
      Opt_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Option (Long_Name => "count");
      Env_Ref : constant Port_Args.Argument_Access := Port_Args.Create_Environment_Variable (Name => "COUNT");
      Arg     : constant Port_Args.Integer_Argument_Access := Port_Args.Integer_Argument_Access (Arg_Ref);
      Opt     : constant Port_Args.Integer_Option_Access := Port_Args.Integer_Option_Access (Opt_Ref);
      Env     : constant Port_Env_Access := Port_Env_Access (Env_Ref);
      Long    : constant String_Type := To_String_Type ("12345");
      Fit     : constant String_Type := To_String_Type ("8080");
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Port_Ingress.Store_Text (Port_Args.Integer_Argument (Arg.all), Long, 4, Outcome);
      Assert_Rejected (Outcome, "integer argument text");
      Assert (Port_Args.Value_Count (Arg_Ref) = 0, "integer argument text: a refused text is not stored");
      Port_Ingress.Store_Text (Port_Args.Integer_Argument (Arg.all), Fit, 4, Outcome);
      Assert_Accepted (Outcome, "integer argument text");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Argument (Arg.all), Long, "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer argument ingress");
      Assert (Port_Args.Value_Count (Arg_Ref) = 1, "integer argument ingress: a refused text leaves the value");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Argument (Arg.all), Fit, "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer argument ingress");
      Assert (Port_Args.Value_Count (Arg_Ref) = 2, "integer argument ingress: a text at the limit is stored");

      Port_Ingress.Store_Text (Port_Args.Integer_Option (Opt.all), Long, 4, Outcome);
      Assert_Rejected (Outcome, "integer option text");
      Assert (Port_Args.Value_Count (Opt_Ref) = 0, "integer option text: a refused text is not stored");
      Port_Ingress.Store_Text (Port_Args.Integer_Option (Opt.all), Fit, 4, Outcome);
      Assert_Accepted (Outcome, "integer option text");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Option (Opt.all), Long, "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer option ingress");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Option (Opt.all), Fit, "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer option ingress");
      Assert (Port_Args.Value_Count (Opt_Ref) = 2, "integer option ingress: only the texts at the limit are stored");

      Port_Ingress.Store_Text (Port_Args.Integer_Environment_Variable (Env.all), Long, 4, Outcome);
      Assert_Rejected (Outcome, "integer environment variable text");
      Assert (Port_Args.Value_Count (Env_Ref) = 0, "integer environment variable text: a refused text is not stored");
      Port_Ingress.Store_Text (Port_Args.Integer_Environment_Variable (Env.all), Fit, 4, Outcome);
      Assert_Accepted (Outcome, "integer environment variable text");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Environment_Variable (Env.all), Long, "12345", 4, Outcome);
      Assert_Rejected (Outcome, "integer environment variable ingress");
      Port_Ingress.Store_Ingress (Port_Args.Integer_Environment_Variable (Env.all), Fit, "8080", 4, Outcome);
      Assert_Accepted (Outcome, "integer environment variable ingress");
   end Test_Integer_Text_Length_Boundary;

   --  The same for the float kinds: "50" above the limit 1 is refused and stored nowhere, at the limit 2 it is stored.
   procedure Test_Float_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: seam test of the injectable ingress length limit (coverage ratchet, A-U5a-9)
      pragma Unreferenced (T);
      Arg_Ref : constant Pct_Args.Argument_Access := Pct_Args.Create_Argument (Name => To_String_Type ("share"));
      Opt_Ref : constant Pct_Args.Argument_Access := Pct_Args.Create_Option (Long_Name => To_String_Type ("share"));
      Env_Ref : constant Pct_Args.Argument_Access :=
        Pct_Args.Create_Environment_Variable (Name => To_String_Type ("SHARE"));
      Arg     : constant Pct_Args.Float_Argument_Access := Pct_Args.Float_Argument_Access (Arg_Ref);
      Opt     : constant Pct_Args.Float_Option_Access := Pct_Args.Float_Option_Access (Opt_Ref);
      Env     : constant Pct_Env_Access := Pct_Env_Access (Env_Ref);
      Text    : constant String_Type := To_String_Type ("50");
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Pct_Ingress.Store_Text (Pct_Args.Float_Argument (Arg.all), Text, 1, Outcome);
      Assert_Rejected (Outcome, "float argument text");
      Assert (Pct_Args.Value_Count (Arg_Ref) = 0, "float argument text: a refused text is not stored");
      Pct_Ingress.Store_Text (Pct_Args.Float_Argument (Arg.all), Text, 2, Outcome);
      Assert_Accepted (Outcome, "float argument text");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Argument (Arg.all), Text, "50", 1, Outcome);
      Assert_Rejected (Outcome, "float argument ingress");
      Assert (Pct_Args.Value_Count (Arg_Ref) = 1, "float argument ingress: a refused text leaves the value");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Argument (Arg.all), Text, "50", 2, Outcome);
      Assert_Accepted (Outcome, "float argument ingress");
      Assert (Pct_Args.Value_Count (Arg_Ref) = 2, "float argument ingress: a text at the limit is stored");

      Pct_Ingress.Store_Text (Pct_Args.Float_Option (Opt.all), Text, 1, Outcome);
      Assert_Rejected (Outcome, "float option text");
      Assert (Pct_Args.Value_Count (Opt_Ref) = 0, "float option text: a refused text is not stored");
      Pct_Ingress.Store_Text (Pct_Args.Float_Option (Opt.all), Text, 2, Outcome);
      Assert_Accepted (Outcome, "float option text");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Option (Opt.all), Text, "50", 1, Outcome);
      Assert_Rejected (Outcome, "float option ingress");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Option (Opt.all), Text, "50", 2, Outcome);
      Assert_Accepted (Outcome, "float option ingress");
      Assert (Pct_Args.Value_Count (Opt_Ref) = 2, "float option ingress: only the texts at the limit are stored");

      Pct_Ingress.Store_Text (Pct_Args.Float_Environment_Variable (Env.all), Text, 1, Outcome);
      Assert_Rejected (Outcome, "float environment variable text");
      Assert (Pct_Args.Value_Count (Env_Ref) = 0, "float environment variable text: a refused text is not stored");
      Pct_Ingress.Store_Text (Pct_Args.Float_Environment_Variable (Env.all), Text, 2, Outcome);
      Assert_Accepted (Outcome, "float environment variable text");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Environment_Variable (Env.all), Text, "50", 1, Outcome);
      Assert_Rejected (Outcome, "float environment variable ingress");
      Pct_Ingress.Store_Ingress (Pct_Args.Float_Environment_Variable (Env.all), Text, "50", 2, Outcome);
      Assert_Accepted (Outcome, "float environment variable ingress");
   end Test_Float_Text_Length_Boundary;

   --  A boolean form above the limit is refused on its length, before it is converted, through the text and the
   --  raw-octets forms of the boolean argument and option: "yes" at the limit 2 gets the ingress message and nothing is
   --  stored, "yes" at 3 is stored, with its raw octets for the ingress form.
   procedure Test_Boolean_Form_Text_Length_Boundary (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: seam test of the injectable ingress length limit (coverage ratchet, A-U5a-9)
      pragma Unreferenced (T);
      Text_Arg : constant Aclida.CLI.Arguments.Argument_Access := Bool_Forms.Create_Argument (Name => "flag");
      Ingr_Arg : constant Aclida.CLI.Arguments.Argument_Access := Bool_Forms.Create_Argument (Name => "flag");
      Text_Opt : constant Aclida.CLI.Arguments.Argument_Access := Bool_Forms.Create_Option (Long_Name => "flag");
      Ingr_Opt : constant Aclida.CLI.Arguments.Argument_Access := Bool_Forms.Create_Option (Long_Name => "flag");
      Form     : constant String_Type := To_String_Type ("yes");
      Outcome  : Aclida.CLI.Types.Validation_Result;

      function Raw_Count (Arg : Aclida.CLI.Arguments.Argument_Access) return Natural
      is (Natural (Aclida.CLI.Native_Vectors.Length (Aclida.CLI.Arguments.Get_Raw_Values (Arg))));
   begin
      Bool_Store.Store_Text (Bool_Enums.Enum_Argument'Class (Text_Arg.all), Form, 2, Outcome);
      Assert_Rejected (Outcome, "boolean argument text");
      Assert (Raw_Count (Text_Arg) = 0, "boolean argument text: a refused form is not stored");
      Bool_Store.Store_Text (Bool_Enums.Enum_Argument'Class (Text_Arg.all), Form, 3, Outcome);
      Assert_Accepted (Outcome, "boolean argument text");
      Assert (Raw_Count (Text_Arg) = 1, "boolean argument text: a form at the limit is stored");

      Bool_Store.Store_Ingress (Bool_Enums.Enum_Argument'Class (Ingr_Arg.all), Form, "YES", 2, Outcome);
      Assert_Rejected (Outcome, "boolean argument ingress");
      Assert (Raw_Count (Ingr_Arg) = 0, "boolean argument ingress: a refused form is not stored");
      Bool_Store.Store_Ingress (Bool_Enums.Enum_Argument'Class (Ingr_Arg.all), Form, "YES", 3, Outcome);
      Assert_Accepted (Outcome, "boolean argument ingress");
      Assert
        (Aclida.CLI.Native_Vectors.Element (Aclida.CLI.Arguments.Get_Raw_Values (Ingr_Arg), 1) = "YES",
         "boolean argument ingress: the raw octets are kept");

      Bool_Store.Store_Text (Bool_Enums.Enum_Option'Class (Text_Opt.all), Form, 2, Outcome);
      Assert_Rejected (Outcome, "boolean option text");
      Assert (Raw_Count (Text_Opt) = 0, "boolean option text: a refused form is not stored");
      Bool_Store.Store_Text (Bool_Enums.Enum_Option'Class (Text_Opt.all), Form, 3, Outcome);
      Assert_Accepted (Outcome, "boolean option text");
      Assert (Raw_Count (Text_Opt) = 1, "boolean option text: a form at the limit is stored");

      Bool_Store.Store_Ingress (Bool_Enums.Enum_Option'Class (Ingr_Opt.all), Form, "YES", 2, Outcome);
      Assert_Rejected (Outcome, "boolean option ingress");
      Assert (Raw_Count (Ingr_Opt) = 0, "boolean option ingress: a refused form is not stored");
      Bool_Store.Store_Ingress (Bool_Enums.Enum_Option'Class (Ingr_Opt.all), Form, "YES", 3, Outcome);
      Assert_Accepted (Outcome, "boolean option ingress");
      Assert
        (Aclida.CLI.Native_Vectors.Element (Aclida.CLI.Arguments.Get_Raw_Values (Ingr_Opt), 1) = "YES",
         "boolean option ingress: the raw octets are kept");
   end Test_Boolean_Form_Text_Length_Boundary;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Typed_Limit_Test_Case));
      return Result;
   end Suite;

end Aclida_Typed_Ingress_Limit_Tests;
