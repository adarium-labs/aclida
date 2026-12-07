-------------------------------------------------------------------------------
--  Aclida_Raw_Values_Tests - Vector of native octets and Get_Raw_Values
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Containers;
with Aclida.CLI.Arguments;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types;     use String_Types;

package body Aclida_Raw_Values_Tests is

   package Native renames Aclida.CLI.Native_Vectors;

   use type Ada.Containers.Count_Type;

   type Count_Value is range 0 .. 65_535;
   type Byte_Value is mod 256;
   type Ratio_Value is digits 9 range 0.0 .. 100.0;
   type Step_Value is delta 0.25 range 0.0 .. 100.0;
   type Shade is (Light, Dark);

   package Counts is new Aclida.CLI.Types.Constrained.Integers (T => Count_Value);
   package Bytes is new Aclida.CLI.Types.Constrained.Modular (T => Byte_Value);
   package Ratios is new Aclida.CLI.Types.Constrained.Floats (T => Ratio_Value);
   package Steps is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Step_Value);
   package Shades is new Aclida.CLI.Types.Constrained.Enumerations (T => Shade);
   package Texts is new Aclida.CLI.Types.Constrained.Strings;

   --  A test-only environment variable that keeps the default Add_Value_From_Ingress of Environment_Variable: it
   --  overrides only what the base type leaves abstract.
   type Default_Ingress_Variable is new Aclida.CLI.Arguments.Environment_Variable with null record;
   type Default_Ingress_Access is access all Default_Ingress_Variable;

   overriding
   function Is_Set (Argument_Instance : access Default_Ingress_Variable) return Boolean;

   overriding
   procedure Reset (Argument_Instance : in out Default_Ingress_Variable) is null;

   overriding
   procedure Add_Value_From_String
     (Argument_Instance : in out Default_Ingress_Variable;
      Value             : String_Type;
      Outcome           : out Aclida.CLI.Types.Validation_Result);

   overriding
   procedure Check_Validators
     (Argument_Instance : access Default_Ingress_Variable;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome);

   overriding
   function Is_Set (Argument_Instance : access Default_Ingress_Variable) return Boolean is
      pragma Unreferenced (Argument_Instance);
   begin
      return False;
   end Is_Set;

   overriding
   procedure Add_Value_From_String
     (Argument_Instance : in out Default_Ingress_Variable;
      Value             : String_Type;
      Outcome           : out Aclida.CLI.Types.Validation_Result)
   is
      pragma Unreferenced (Argument_Instance, Value);
   begin
      Outcome := Aclida.CLI.Types.Validation_Success;
   end Add_Value_From_String;

   overriding
   procedure Check_Validators
     (Argument_Instance : access Default_Ingress_Variable;
      Result            : out Aclida.CLI.Types.Validation_Result;
      Outcome           : out Aclida.CLI.Callback_Outcome.Outcome)
   is
      pragma Unreferenced (Argument_Instance);
   begin
      Result := Aclida.CLI.Types.Validation_Success;
      Outcome := Aclida.CLI.Callback_Outcome.Success;
   end Check_Validators;

   type Raw_Values_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   procedure Register_Tests (T : in out Raw_Values_Test_Case);

   overriding
   function Name (T : Raw_Values_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Native octets vector and Get_Raw_Values (ADR-0045 section 4)");
   end Name;

   procedure Test_Native_Empty_Vector_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Native_Append_Keeps_Order_And_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Raw_Values_Without_Value_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Argument_Raw_Values_Keep_Octets_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Integer_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Raw_Values_Default_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Modular_Raw_Values_Without_Value_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Float_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Fixed_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Enum_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_String_Raw_Values_Keep_Octets_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Default_Environment_Ingress_Stores_Raw (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   procedure Register_Tests (T : in out Raw_Values_Test_Case) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Native_Empty_Vector_Is_Empty'Access, AUnit.Format ("Empty native vector has length 0")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Native_Append_Keeps_Order_And_Octets'Access,
          AUnit.Format ("Native vector keeps order and non-UTF-8 octets intact")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Raw_Values_Without_Value_Is_Empty'Access,
          AUnit.Format ("Argument without value: Get_Raw_Values is empty")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Argument_Raw_Values_Keep_Octets_In_Order'Access,
          AUnit.Format ("Argument: Get_Raw_Values keeps each value's octets, in order")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Integer_Raw_Values_Keep_Each_Spelling'Access,
          AUnit.Format ("Integer: Get_Raw_Values keeps each spelling (007, 0x2A)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Modular_Raw_Values_Keep_Each_Spelling'Access,
          AUnit.Format ("Modular: Get_Raw_Values keeps each spelling (007, 008)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Modular_Raw_Values_Default_Is_Text'Access,
          AUnit.Format ("Modular: Get_Raw_Values of a default is the text of Get_Value")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Modular_Raw_Values_Without_Value_Is_Empty'Access,
          AUnit.Format ("Modular: no value and no default gives an empty vector")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Float_Raw_Values_Keep_Each_Spelling'Access, AUnit.Format ("Float: Get_Raw_Values keeps each spelling")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fixed_Raw_Values_Keep_Each_Spelling'Access,
          AUnit.Format ("Fixed-point: Get_Raw_Values keeps each spelling")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Enum_Raw_Values_Keep_Each_Spelling'Access,
          AUnit.Format ("Enumeration: Get_Raw_Values keeps each spelling")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_String_Raw_Values_Keep_Octets_In_Order'Access,
          AUnit.Format ("String: Get_Raw_Values keeps each value's octets, in order")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Default_Environment_Ingress_Stores_Raw'Access,
          AUnit.Format ("Environment_Variable default ingress stores the raw octets")));
   end Register_Tests;

   --  The vector of no argument is empty.
   procedure Test_Native_Empty_Vector_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, Native_Vectors container API (A2): no LLR states it (O-U3-11)
      pragma Unreferenced (T);
      V : constant Native.Vector := Native.Empty_Vector;
   begin
      Assert (Native.Length (V) = 0, "an empty native vector must have length 0");
   end Test_Native_Empty_Vector_Is_Empty;

   --  Elements come back in append order, lower bound 1, with the octets as appended (an ill-formed sequence included).
   procedure Test_Native_Append_Keeps_Order_And_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, Native_Vectors container API (A2): no LLR states it (O-U3-11)
      pragma Unreferenced (T);
      Bad : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Raw : constant String := "x" & Character'Val (16#FF#) & Character'Val (16#C3#);
      V   : Native.Vector := Native.Empty_Vector;
   begin
      Native.Append (V, "first");
      Native.Append (V, "");
      Native.Append (V, Bad);
      Native.Append (V, Raw);
      Assert (Native.Length (V) = 4, "four appends must give length 4");
      Assert (Native.Element (V, 1) = "first", "element 1 must be the first appended");
      Assert (Native.Element (V, 1)'First = 1, "element 1 must have lower bound 1");
      Assert (Native.Element (V, 2) = "", "element 2 must be the empty argument");
      Assert (Native.Element (V, 3) = Bad, "element 3 must keep its octets");
      Assert (Character'Pos (Native.Element (V, 3) (4)) = 16#E9#, "the ill-formed octet E9 must be kept, not replaced");
      Assert (Native.Element (V, 4) = Raw, "element 4 must keep the octets FF and C3");
      Assert (Native.Element (V, 1) = "first", "earlier elements are unchanged by later appends");
   end Test_Native_Append_Keeps_Order_And_Octets;

   --  An argument without value has no raw value to return.
   procedure Test_Argument_Raw_Values_Without_Value_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.62
      pragma Unreferenced (T);
      Handle : constant Aclida.CLI.Arguments.Argument_Access := new Aclida.CLI.Arguments.Argument;
      V      : constant Native.Vector := Aclida.CLI.Arguments.Get_Raw_Values (Handle);
   begin
      Assert (Native.Length (V) = 0, "an argument without value must give an empty vector");
   end Test_Argument_Raw_Values_Without_Value_Is_Empty;

   --  Each value keeps its own octets, the first being the raw value of Get_Raw_Value.
   procedure Test_Argument_Raw_Values_Keep_Octets_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Bad     : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Input   : constant String_Type := To_String_Type (Bad);
      Handle  : constant Aclida.CLI.Arguments.Argument_Access := new Aclida.CLI.Arguments.Argument;
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Handle.all, To_String_Type ("a"), "a", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Handle.all, Input, Bad, Outcome);
      declare
         V : constant Native.Vector := Aclida.CLI.Arguments.Get_Raw_Values (Handle);
      begin
         Assert (Native.Length (V) = 2, "two values must give two raw values");
         Assert (Native.Element (V, 1) = "a", "raw value 1 must be the first value's octets");
         Assert (Native.Element (V, 2) = Bad, "raw value 2 must keep the octets E9 of the second value");
         Assert
           (Native.Element (V, 1) = Aclida.CLI.Arguments.Get_Raw_Value (Handle),
            "the first raw value must be Get_Raw_Value");
      end;
   end Test_Argument_Raw_Values_Keep_Octets_In_Order;

   --  Several occurrences of an integer argument: the spelling of each (007 and 0x2A) is kept, and equals the
   --  raw value of the same index.
   procedure Test_Integer_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Counts.Create_Argument (Name => To_String_Type ("count"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("007"), "007", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "007 must be accepted");
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("0x2A"), "0x2A", Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "0x2A must be accepted");
      declare
         V : constant Native.Vector := Counts.Get_Raw_Values (Arg);
      begin
         Assert
           (Native.Length (V) = Ada.Containers.Count_Type (Counts.Value_Count (Arg)), "length must be Value_Count");
         Assert (Native.Length (V) = 2, "two occurrences must give two raw values");
         Assert (Native.Element (V, 1) = "007", "raw value 1 must keep the spelling 007");
         Assert (Native.Element (V, 2) = "0x2A", "raw value 2 must keep the spelling 0x2A");
         for I in 1 .. Counts.Value_Count (Arg) loop
            Assert
              (Native.Element (V, I) = Counts.Get_Raw_Value_At (Arg, I),
               "raw value at" & Integer'Image (I) & " must equal Get_Raw_Value_At");
         end loop;
      end;
   end Test_Integer_Raw_Values_Keep_Each_Spelling;

   procedure Test_Modular_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Argument (Name => To_String_Type ("bytes"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("007"), "007", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("008"), "008", Outcome);
      declare
         V : constant Native.Vector := Bytes.Get_Raw_Values (Arg);
      begin
         Assert (Native.Length (V) = 2, "two occurrences must give two raw values");
         Assert (Native.Element (V, 1) = "007", "raw value 1 must keep 007");
         Assert (Native.Element (V, 2) = "008", "raw value 2 must keep 008");
         for I in 1 .. Bytes.Value_Count (Arg) loop
            Assert
              (Native.Element (V, I) = Bytes.Get_Raw_Value_At (Arg, I),
               "raw value at" & Integer'Image (I) & " must equal Get_Raw_Value_At");
         end loop;
      end;
   end Test_Modular_Raw_Values_Keep_Each_Spelling;

   --  A default, not from the ingress, has the text Get_Value renders as its raw value.
   procedure Test_Modular_Raw_Values_Default_Is_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.60
      pragma Unreferenced (T);
      Opt : constant Aclida.CLI.Arguments.Argument_Access :=
        Bytes.Create_Option (Long_Name => To_String_Type ("level"), Default => 9);
      V   : constant Native.Vector := Bytes.Get_Raw_Values (Opt);
   begin
      Assert (Native.Length (V) = Ada.Containers.Count_Type (Bytes.Value_Count (Opt)), "length must be Value_Count");
      Assert (Native.Length (V) = 1, "a default gives one raw value");
      Assert (Native.Element (V, 1) = "9", "the raw value of a default is the text of Get_Value");
   end Test_Modular_Raw_Values_Default_Is_Text;

   procedure Test_Modular_Raw_Values_Without_Value_Is_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.62
      pragma Unreferenced (T);
      Arg : constant Aclida.CLI.Arguments.Argument_Access := Bytes.Create_Argument (Name => To_String_Type ("none"));
      V   : constant Native.Vector := Bytes.Get_Raw_Values (Arg);
   begin
      Assert (Native.Length (V) = 0, "no value and no default must give an empty vector");
   end Test_Modular_Raw_Values_Without_Value_Is_Empty;

   procedure Test_Float_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Ratios.Create_Argument (Name => To_String_Type ("ratio"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("1.50"), "1.50", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("2.00"), "2.00", Outcome);
      declare
         V : constant Native.Vector := Ratios.Get_Raw_Values (Arg);
      begin
         Assert (Native.Length (V) = 2, "two occurrences must give two raw values");
         Assert (Native.Element (V, 1) = "1.50", "raw value 1 must keep 1.50");
         Assert (Native.Element (V, 2) = "2.00", "raw value 2 must keep 2.00");
      end;
   end Test_Float_Raw_Values_Keep_Each_Spelling;

   procedure Test_Fixed_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Steps.Create_Argument (Name => To_String_Type ("step"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("2.50"), "2.50", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("1.25"), "1.25", Outcome);
      declare
         V : constant Native.Vector := Steps.Get_Raw_Values (Arg);
      begin
         Assert (Native.Length (V) = 2, "two occurrences must give two raw values");
         Assert (Native.Element (V, 1) = "2.50", "raw value 1 must keep 2.50");
         Assert (Native.Element (V, 2) = "1.25", "raw value 2 must keep 1.25");
      end;
   end Test_Fixed_Raw_Values_Keep_Each_Spelling;

   procedure Test_Enum_Raw_Values_Keep_Each_Spelling (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Shades.Create_Argument (Name => To_String_Type ("shade"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("Dark"), "Dark", Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("Light"), "Light", Outcome);
      declare
         V : constant Native.Vector := Shades.Get_Raw_Values (Arg);
      begin
         Assert (Native.Length (V) = 2, "two occurrences must give two raw values");
         Assert (Native.Element (V, 1) = "Dark", "raw value 1 must keep Dark");
         Assert (Native.Element (V, 2) = "Light", "raw value 2 must keep Light");
      end;
   end Test_Enum_Raw_Values_Keep_Each_Spelling;

   --  A string argument keeps the octets received of each value, ill-formed ones included.
   procedure Test_String_Raw_Values_Keep_Octets_In_Order (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.58
      pragma Unreferenced (T);
      Bad     : constant String := "caf" & Character'Val (16#E9#) & ".txt";
      Input   : constant String_Type := To_String_Type (Bad);
      Arg     : constant Aclida.CLI.Arguments.Argument_Access :=
        Texts.Create_Argument (Name => To_String_Type ("name"));
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, Input, Bad, Outcome);
      Aclida.CLI.Arguments.Add_Value_From_Ingress (Arg.all, To_String_Type ("a"), "a", Outcome);
      declare
         V : constant Native.Vector := Texts.Get_Raw_Values (Arg);
      begin
         Assert (Native.Length (V) = 2, "two values must give two raw values");
         Assert (Native.Element (V, 1) = Bad, "raw value 1 must keep the octets E9 of the first value");
         Assert (Native.Element (V, 2) = "a", "raw value 2 must be the second value's octets");
      end;
   end Test_String_Raw_Values_Keep_Octets_In_Order;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Raw_Values_Test_Case));
      return Result;
   end Suite;

   --  The default Add_Value_From_Ingress of Environment_Variable stores the text and the raw octets of the value.
   procedure Test_Default_Environment_Ingress_Stores_Raw (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: default primitive of the Environment_Variable base type; no LLR states it on its own
      pragma Unreferenced (T);
      Variable : constant Default_Ingress_Access := new Default_Ingress_Variable;
      Handle   : constant Aclida.CLI.Arguments.Argument_Access := Aclida.CLI.Arguments.Argument_Access (Variable);
      Raw      : constant String := "a" & Character'Val (16#C3#) & Character'Val (16#28#);
      Outcome  : Aclida.CLI.Types.Validation_Result;
   begin
      Variable.Add_Value_From_Ingress (To_String_Type ("a?("), Raw, Outcome);
      Assert (Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome), "the value is accepted");
      Assert (Aclida.CLI.Arguments.Get_Raw_Value (Handle) = Raw, "the raw value is the octets received");
   end Test_Default_Environment_Ingress_Stores_Raw;

end Aclida_Raw_Values_Tests;
