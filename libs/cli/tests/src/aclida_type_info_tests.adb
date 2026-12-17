with Aclida.Containers.String_Vectors;
-------------------------------------------------------------------------------
--  Aclida_Type_Info_Tests - Typed-value introspection (Get_Type_Info)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-007)

with Aclida.UTF_8;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Types;
with Aclida.CLI.Types.Constrained.Booleans;
with Aclida.CLI.Types.Constrained.Enumerations;
with Aclida.CLI.Types.Constrained.Fixed_Point;
with Aclida.CLI.Types.Constrained.Floats;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Type_Info_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Bools renames Aclida.CLI.Types.Constrained.Booleans;

   use type Args.Value_Type_Kind;

   function "+" (S : String) return String_Type renames To_String_Type;

   type Port is range 1 .. 65_535;
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port);

   type Byte is mod 256;
   package Byte_Args is new Aclida.CLI.Types.Constrained.Modular (T => Byte);

   type Word64 is mod 2**64;
   package Word_Args is new Aclida.CLI.Types.Constrained.Modular (T => Word64);

   type Ratio is digits 6 range 0.0 .. 1.5;
   package Ratio_Args is new Aclida.CLI.Types.Constrained.Floats (T => Ratio);

   type Money is delta 0.01 range 0.0 .. 100.0;
   for Money'Small use 0.01;
   package Money_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Money);

   type Coarse is delta 0.1 range -5.0 .. 5.0;
   for Coarse'Small use 0.1;
   package Coarse_Args is new Aclida.CLI.Types.Constrained.Fixed_Point (T => Coarse);

   type Format is (Json, Yaml, Plain_Text);
   package Format_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Format);

   package Text_Args is new Aclida.CLI.Types.Constrained.Strings;

   --  An entity of no constrained type
   type Plain_Argument is new Args.Argument with null record;

   function Port_Ok (Value : Port) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Port_Ok;

   function Text_Ok (Value : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Types.Validation_Result is
      pragma Unreferenced (Value);
   begin
      return Aclida.CLI.Types.Validation_Success;
   end Text_Ok;

   function Info (A : Args.Argument_Access) return Args.Type_Info
   is (Args.Get_Type_Info (A.all));

   function Img (S : String_Type) return String
   is (To_UTF_8 (S));

   function Txt (I : Aclida.CLI.Arguments.Type_Info; F : Aclida.CLI.Arguments.Type_Info_Text.Field) return String_Type
   is (To_String_Type (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, F)));

   function Texts (V : Aclida.Containers.String_Vectors.Vector) return String is
      Result : String_Type := +"";
   begin
      for I in 1 .. Natural (Aclida.Containers.String_Vectors.Length (V)) loop
         if I > 1 then
            Result := Result & String'(",");
         end if;
         Result := Result & To_String_Type (Aclida.Containers.String_Vectors.Element (V, I));
      end loop;
      return To_UTF_8 (Result);
   end Texts;

   type Type_Info_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Type_Info_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Type_Info_Test);

   overriding
   function Name (T : Type_Info_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Typed-value introspection: Get_Type_Info (ADR-0033 §5)");
   end Name;

   procedure Test_Untyped_And_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info kind of an untyped argument and of a flag, read in memory; no Command IR is
      --  serialized, so the x-aclida-type omission rule of llr_21_command_ir_json_dump.22 is not exercised
      pragma Unreferenced (T);
      Plain : Plain_Argument;
      Flag  : constant Args.Flag_Access := Args.New_Flag (Long_Name => "verbose");
   begin
      Assert
        (Args.Get_Type_Info (Args.Abstract_Argument'Class (Plain)).Kind = Args.Kind_Untyped,
         "a plain argument is untyped");
      Assert (Info (Args.To_Argument_Access (Flag)).Kind = Args.Kind_Flag, "a flag is a flag");
      Assert (Info (Args.To_Argument_Access (Flag)).Validator_Count = 0, "a flag has no validator");
   end Test_Untyped_And_Flag;

   procedure Test_Integer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info integer bounds, radix and validator counts read in memory; no Command IR is
      --  serialized (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := Port_Args.Create_Option (Long_Name => "port");
      Pos : constant Args.Argument_Access := Port_Args.Create_Argument (Name => "port");
      Env : constant Args.Argument_Access := Port_Args.Create_Environment_Variable (Name => "PORT");
   begin
      Port_Args.Add_Validator (Opt, Port_Ok'Access);
      Port_Args.Add_Validator (Opt, Port_Ok'Access);
      Port_Args.Set_Type_Validator (Opt, Port_Ok'Access);
      declare
         I : constant Args.Type_Info := Info (Opt);
      begin
         Assert (I.Kind = Args.Kind_Integer, "integer kind");
         Assert
           (Img
              (To_String_Type
                 (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Minimum)))
            = "1"
            and then Img
                       (To_String_Type
                          (Aclida.CLI.Arguments.Type_Info_Text.Text
                             (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Maximum)))
                     = "65535",
            "bounds 1 .. 65535: "
            & Img
                (To_String_Type
                   (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Maximum))));
         Assert (I.Accepts_Radix, "radix literals");
         Assert (I.Validator_Count = 2 and then I.Has_Type_Validator, "two validators and a type validator");
         Assert
           (Length
              (To_String_Type
                 (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Modulus)))
            = 0
            and then I.Float_Digits = 1,
            "no modular / float facts");
      end;
      Assert (Info (Pos).Kind = Args.Kind_Integer and then Info (Pos).Validator_Count = 0, "positional");
      Assert (not Info (Pos).Has_Type_Validator, "positional: no type validator");
      Assert
        (Info (Env).Kind = Args.Kind_Integer
         and then Img (Txt (Info (Env), Aclida.CLI.Arguments.Type_Info_Text.Minimum)) = "1",
         "environment variable");
   end Test_Integer;

   procedure Test_Modular (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info modular bounds and modulus read in memory; no Command IR is serialized
      --  (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      B : constant Args.Argument_Access := Byte_Args.Create_Option (Long_Name => "byte");
      W : constant Args.Argument_Access := Word_Args.Create_Environment_Variable (Name => "WORD");
      P : constant Args.Argument_Access := Byte_Args.Create_Argument (Name => "b");
   begin
      Assert (Info (B).Kind = Args.Kind_Modular, "modular kind");
      Assert
        (Img (Txt (Info (B), Aclida.CLI.Arguments.Type_Info_Text.Minimum)) = "0"
         and then Img (Txt (Info (B), Aclida.CLI.Arguments.Type_Info_Text.Maximum)) = "255",
         "bounds 0 .. 255");
      Assert
        (Img (Txt (Info (B), Aclida.CLI.Arguments.Type_Info_Text.Modulus)) = "256",
         "modulus 256: " & Img (Txt (Info (B), Aclida.CLI.Arguments.Type_Info_Text.Modulus)));
      Assert (Info (B).Accepts_Radix, "radix literals");
      Assert
        (Img (Txt (Info (W), Aclida.CLI.Arguments.Type_Info_Text.Modulus)) = "18446744073709551616",
         "modulus 2**64: " & Img (Txt (Info (W), Aclida.CLI.Arguments.Type_Info_Text.Modulus)));
      Assert
        (Img (Txt (Info (W), Aclida.CLI.Arguments.Type_Info_Text.Maximum)) = "18446744073709551615", "max 2**64-1");
      Assert (Img (Txt (Info (P), Aclida.CLI.Arguments.Type_Info_Text.Modulus)) = "256", "positional");
   end Test_Modular;

   procedure Test_Float (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info float bounds and digits read in memory; no Command IR is serialized
      --  (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      R : constant Args.Argument_Access := Ratio_Args.Create_Option (Long_Name => "ratio");
      E : constant Args.Argument_Access := Ratio_Args.Create_Environment_Variable (Name => "RATIO");
   begin
      Assert (Info (R).Kind = Args.Kind_Float, "float kind");
      Assert
        (Img (Txt (Info (R), Aclida.CLI.Arguments.Type_Info_Text.Minimum)) = "0"
         and then Img (Txt (Info (R), Aclida.CLI.Arguments.Type_Info_Text.Maximum)) = "1.5",
         "bounds as the help prints them: "
         & Img (Txt (Info (R), Aclida.CLI.Arguments.Type_Info_Text.Minimum))
         & " .. "
         & Img (Txt (Info (R), Aclida.CLI.Arguments.Type_Info_Text.Maximum)));
      Assert (Info (R).Float_Digits = 6, "digits 6");
      Assert (not Info (R).Accepts_Radix, "no radix literals");
      Assert (Info (E).Kind = Args.Kind_Float and then Info (E).Float_Digits = 6, "environment variable");
   end Test_Float;

   procedure Test_Fixed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info fixed-point bounds and delta read in memory; no Command IR is serialized
      --  (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      M : constant Args.Argument_Access := Money_Args.Create_Option (Long_Name => "price");
      C : constant Args.Argument_Access := Coarse_Args.Create_Argument (Name => "offset");
   begin
      Assert (Info (M).Kind = Args.Kind_Fixed_Point, "fixed kind");
      Assert
        (Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Minimum)) = "0"
         and then Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Maximum)) = "100",
         "bounds: "
         & Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Minimum))
         & " .. "
         & Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Maximum)));
      Assert
        (Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Delta_Image)) = "0.01",
         "delta 0.01: " & Img (Txt (Info (M), Aclida.CLI.Arguments.Type_Info_Text.Delta_Image)));
      Assert
        (Img (Txt (Info (C), Aclida.CLI.Arguments.Type_Info_Text.Delta_Image)) = "0.1",
         "delta 0.1: " & Img (Txt (Info (C), Aclida.CLI.Arguments.Type_Info_Text.Delta_Image)));
      Assert
        (Img (Txt (Info (C), Aclida.CLI.Arguments.Type_Info_Text.Minimum)) = "-5"
         and then Img (Txt (Info (C), Aclida.CLI.Arguments.Type_Info_Text.Maximum)) = "5",
         "signed bounds");
   end Test_Fixed;

   procedure Test_Enumeration (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info enumeration values, images, aliases and descriptions read in memory; no Command IR
      --  is serialized (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      F : constant Args.Argument_Access := Format_Args.Create_Option (Long_Name => "format");
      I : Args.Type_Info;

      function Value (Index : Positive) return Args.Enumeration_Value_Info
      is (Args.Enumeration_Value_Info_Vectors.Element (I.Values, Index));
   begin
      Format_Args.Add_Alias_For (F, Yaml, "YML");
      Format_Args.Set_Value_Description (Json, "JavaScript Object Notation");
      I := Info (F);
      Assert (I.Kind = Args.Kind_Enumeration and then I.Case_Insensitive, "enumeration, case-insensitive");
      Assert (Natural (Args.Enumeration_Value_Info_Vectors.Length (I.Values)) = 3, "three values");
      Assert
        (Img (To_String_Type (Aclida.CLI.Arguments.Value_Of (Value (1)))) = "json"
         and then Img (To_String_Type (Aclida.CLI.Arguments.Image_Of (Value (1)))) = "JSON",
         "json / JSON");
      Assert
        (Img (To_String_Type (Aclida.CLI.Arguments.Description_Of (Value (1)))) = "JavaScript Object Notation",
         "json description");
      Assert
        (Texts (Aclida.CLI.Arguments.Aliases_Of (Value (2))) = "yml",
         "yaml alias: " & Texts (Aclida.CLI.Arguments.Aliases_Of (Value (2))));
      Assert (Texts (Aclida.CLI.Arguments.Aliases_Of (Value (1))) = "", "json: no alias");
      Assert
        (Img (To_String_Type (Aclida.CLI.Arguments.Value_Of (Value (3)))) = "plain-text"
         and then Img (To_String_Type (Aclida.CLI.Arguments.Image_Of (Value (3)))) = "PLAIN_TEXT",
         "plain-text / PLAIN_TEXT: " & Img (To_String_Type (Aclida.CLI.Arguments.Value_Of (Value (3)))));
      Assert (Length (To_String_Type (Aclida.CLI.Arguments.Description_Of (Value (3)))) = 0, "no description");
      Assert
        (Natural
           (Args.Enumeration_Value_Info_Vectors.Length
              (Info (Format_Args.Create_Environment_Variable (Name => "FMT")).Values))
         = 3,
         "environment variable values");
      Format_Args.Reset_Descriptions;
   end Test_Enumeration;

   procedure Test_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info string constraints read in memory; no Command IR is serialized
      --  (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      S       : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => "name");
      Bare    : constant Args.Argument_Access := Text_Args.Create_Environment_Variable (Name => "NAME");
      Allowed : Text_Args.Value_Vector;
      Denied  : Text_Args.Value_Vector;
      I       : Args.Type_Info;
   begin
      Text_Args.Value_Vectors.Append (Allowed, "alpha");
      Text_Args.Value_Vectors.Append (Allowed, "beta");
      Text_Args.Value_Vectors.Append (Denied, "root");
      Text_Args.Length_In_Range (S, 3, 10);
      Text_Args.Require_Non_Empty (S);
      Text_Args.Allow_Only_Characters (S, "abc");
      Text_Args.Forbid_Characters (S, "!");
      Text_Args.Require_Prefix (S, "p-");
      Text_Args.Require_Suffix (S, "-s");
      Text_Args.Require_Substring (S, "mid");
      Text_Args.Allow_Values (S, Allowed);
      Text_Args.Forbid_Values (S, Denied);
      Text_Args.Add_Validator (S, Text_Ok'Access);
      I := Info (S);
      Assert (I.Kind = Args.Kind_Text, "text kind");
      Assert (I.Has_Min_Length and then I.Min_Length = 3, "min length 3");
      Assert (I.Has_Max_Length and then I.Max_Length = 10, "max length 10");
      Assert (I.Non_Empty, "non-empty");
      Assert
        (I.Has_Charset
         and then Img
                    (To_String_Type
                       (Aclida.CLI.Arguments.Type_Info_Text.Text
                          (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Charset)))
                  = "abc",
         "charset");
      Assert
        (I.Has_Forbidden_Charset
         and then Img
                    (To_String_Type
                       (Aclida.CLI.Arguments.Type_Info_Text.Text
                          (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Forbidden_Charset)))
                  = "!",
         "forbidden charset");
      Assert
        (I.Has_Prefix
         and then Img
                    (To_String_Type
                       (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Prefix)))
                  = "p-",
         "prefix");
      Assert
        (I.Has_Suffix
         and then Img
                    (To_String_Type
                       (Aclida.CLI.Arguments.Type_Info_Text.Text (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Suffix)))
                  = "-s",
         "suffix");
      Assert
        (I.Has_Contains
         and then Img
                    (To_String_Type
                       (Aclida.CLI.Arguments.Type_Info_Text.Text
                          (I.Texts, Aclida.CLI.Arguments.Type_Info_Text.Contains)))
                  = "mid",
         "contains");
      Assert
        (I.Has_Allowed_Values and then Texts (Args.Text_Lists.To_Vector (I.Allowed_Values)) = "alpha,beta",
         "allowed values");
      Assert
        (I.Has_Forbidden_Values and then Texts (Args.Text_Lists.To_Vector (I.Forbidden_Values)) = "root",
         "forbidden values");
      Assert (I.Validator_Count = 1 and then not I.Has_Type_Validator, "one validator");

      I := Info (Bare);
      Assert (I.Kind = Args.Kind_Text, "bare text kind");
      Assert
        (not (I.Has_Min_Length
              or else I.Has_Max_Length
              or else I.Non_Empty
              or else I.Has_Charset
              or else I.Has_Forbidden_Charset
              or else I.Has_Prefix
              or else I.Has_Suffix
              or else I.Has_Contains
              or else I.Has_Allowed_Values
              or else I.Has_Forbidden_Values),
         "bare text: no constraint");
   end Test_String;

   procedure Test_Boolean (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info boolean forms and presence semantics read in memory; no Command IR is serialized
      --  (llr_21_command_ir_json_dump.22 states the JSON members)
      pragma Unreferenced (T);
      All_Forms : constant Args.Argument_Access := Bools.Create_Environment_Variable (Name => "DEBUG");
      No_Digits : constant Args.Argument_Access :=
        Bools.Create_Environment_Variable (Name => "TRACE", Enable_Numeric => False, Enable_On_Off => False);
      Force     : constant Args.Argument_Access :=
        Bools.Create_Presence_Environment_Variable (Name => "FORCE_COLOR", Presence_Means => True);
      No_Color  : constant Args.Argument_Access :=
        Bools.Create_Presence_Environment_Variable (Name => "NO_COLOR", Presence_Means => False);
      I         : Args.Type_Info := Info (All_Forms);
   begin
      Assert (I.Kind = Args.Kind_Boolean and then I.Case_Insensitive, "boolean, case-insensitive");
      Assert (I.Yes_No_Form and then I.Numeric_Form and then I.On_Off_Form, "every form");
      Assert (Natural (Args.Enumeration_Value_Info_Vectors.Length (I.Values)) = 0, "no enumeration values");
      I := Info (No_Digits);
      Assert (I.Yes_No_Form and then not I.Numeric_Form and then not I.On_Off_Form, "yes/no only");
      I := Info (Force);
      Assert (I.Kind = Args.Kind_Boolean_Presence and then I.Presence_Means, "presence means true");
      Assert (Natural (Args.Enumeration_Value_Info_Vectors.Length (I.Values)) = 0, "presence: no values");
      I := Info (No_Color);
      Assert (I.Kind = Args.Kind_Boolean_Presence and then not I.Presence_Means, "presence means false");
      Assert (not (I.Yes_No_Form or else I.Numeric_Form or else I.On_Off_Form), "presence: no form");
   end Test_Boolean;

   procedure Test_String_Non_ASCII_Allowed_And_Forbidden_Values (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: Get_Type_Info allowed and forbidden values read in memory; no Command IR is serialized
      pragma Unreferenced (T);
      Acute      : constant Aclida.UTF_8.UTF_8_String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Arrow_Grin : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#E2#)
        & Character'Val (16#86#)
        & Character'Val (16#92#)
        & Character'Val (16#F0#)
        & Character'Val (16#9F#)
        & Character'Val (16#98#)
        & Character'Val (16#80#);
      Label      : constant Args.Argument_Access := Text_Args.Create_Option (Long_Name => "label");
      Allowed    : Text_Args.Value_Vector;
      Denied     : Text_Args.Value_Vector;
      I          : Args.Type_Info;
   begin
      Text_Args.Value_Vectors.Append (Allowed, Acute);
      Text_Args.Value_Vectors.Append (Allowed, Arrow_Grin);
      Text_Args.Value_Vectors.Append (Denied, Acute);
      Text_Args.Allow_Values (Label, Allowed);
      Text_Args.Forbid_Values (Label, Denied);
      I := Info (Label);
      Assert (I.Has_Allowed_Values, "the allowed values must be reported");
      Assert (I.Has_Forbidden_Values, "the forbidden values must be reported");
      Assert (Natural (Args.Text_Lists.Length (I.Allowed_Values)) = 2, "two allowed values must be reported");
      Assert (Args.Text_Lists.Element (I.Allowed_Values, 1) = Acute, "the first allowed value must be e-acute exactly");
      Assert
        (Args.Text_Lists.Element (I.Allowed_Values, 2) = Arrow_Grin,
         "the second allowed value must be arrow then grinning face exactly");
      Assert (Natural (Args.Text_Lists.Length (I.Forbidden_Values)) = 1, "one forbidden value must be reported");
      Assert (Args.Text_Lists.Element (I.Forbidden_Values, 1) = Acute, "the forbidden value must be e-acute exactly");
   end Test_String_Non_ASCII_Allowed_And_Forbidden_Values;

   overriding
   procedure Register_Tests (T : in out Type_Info_Test) is
      use AUnit.Test_Cases.Registration;
   begin
      Register_Routine (T, Test_Untyped_And_Flag'Access, "Untyped argument and flag");
      Register_Routine (T, Test_Integer'Access, "Integer: bounds, radix, validators, three entity types");
      Register_Routine (T, Test_Modular'Access, "Modular: bounds and modulus (2**64 too)");
      Register_Routine (T, Test_Float'Access, "Float: bounds as help prints them, digits");
      Register_Routine (T, Test_Fixed'Access, "Fixed point: bounds and delta");
      Register_Routine (T, Test_Enumeration'Access, "Enumeration: values, images, aliases, descriptions");
      Register_Routine (T, Test_String'Access, "String: every built-in constraint");
      Register_Routine
        (T,
         Test_String_Non_ASCII_Allowed_And_Forbidden_Values'Access,
         "String: allowed and forbidden values keep non-ASCII text exactly");
      Register_Routine (T, Test_Boolean'Access, "Boolean forms and presence");
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := new AUnit.Test_Suites.Test_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Type_Info_Test));
      return Result;
   end Suite;

end Aclida_Type_Info_Tests;
