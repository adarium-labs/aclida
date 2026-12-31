-------------------------------------------------------------------------------
--  Aclida_Compose_Identity_Tests - Compose_Identity helper (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Strings.Fixed;
with Aclida_UTF8_Test_Text; use Aclida_UTF8_Test_Text;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.I18n;
with Aclida.UTF_8;
with Ada.Containers.Indefinite_Vectors;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Compose_Identity_Tests is

   package Arg renames Aclida.CLI.Arguments;
   package I18n renames Aclida.CLI.I18n;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Compose_Identity_Test);

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  A contextual request with up to two ordered parameters.
   function Ctx_Request
     (Msgid : String; P1 : String := ""; P2 : String := ""; Count : Natural := 0) return I18n.Translation_Request
   is
      Request : I18n.Translation_Request :=
        I18n.Make_Request (Kind => I18n.Message_Contextual, Msgid_Text => Msgid, Msgctxt_Text => "annotation");
   begin
      for I in 1 .. Count loop
         I18n.Add_Param (Request, (if I = 1 then P1 elsif I = 2 then P2 else ""));
      end loop;
      return Request;
   end Ctx_Request;

   --  A plural request with one ordered parameter.
   function Plural_Request
     (Msgid : String; Msgid_Plural : String; N : Natural; P : String) return I18n.Translation_Request
   is
      Request : I18n.Translation_Request :=
        I18n.Make_Request
          (Kind => I18n.Message_Plural, Msgid_Text => Msgid, Msgid_Plural_Text => Msgid_Plural, Count => N);
   begin
      I18n.Add_Param (Request, P);
      return Request;
   end Plural_Request;

   --  Identity callback: returns the msgid against which the family is
   --  checked.
   function Raw_Msgid (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String
   is (I18n.Msgid (Request));

   --  Delegating callback: the opt-in path.
   function Composing (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String
   is (I18n.Compose_Identity (Request));

   --  The composed text of Request as a UTF_8_String, for the assertions on UTF_8_String results.
   function Compose_Str (Request : I18n.Translation_Request) return Aclida.UTF_8.UTF_8_String
   is (I18n.Compose_Identity (Request));

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   procedure Test_Compose_Identity_No_Params (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (Compose_Str (Ctx_Request ("Options:")));
   begin
      Assert (Result = "Options:", "a no-parameter template is returned unchanged, got '" & Result & "'");
   end Test_Compose_Identity_No_Params;

   procedure Test_Compose_Identity_Substitutes_In_Order (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (Compose_Str (Ctx_Request ("[env: {0}{1}]", "NAME", ", sensitive", 2)));
   begin
      Assert (Result = "[env: NAME, sensitive]", "the two tokens substitute in order, got '" & Result & "'");
   end Test_Compose_Identity_Substitutes_In_Order;

   procedure Test_Compose_Identity_Repeated_Token (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (Compose_Str (Ctx_Request ("{0}-{0}", "x", "", 1)));
   begin
      Assert (Result = "x-x", "a repeated token substitutes every occurrence, got '" & Result & "'");
   end Test_Compose_Identity_Repeated_Token;

   procedure Test_Compose_Identity_Out_Of_Range_Token_Verbatim (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (Compose_Str (Ctx_Request ("{9} {1}", "x", "", 1)));
   begin
      Assert (Result = "{9} {1}", "out-of-range tokens are copied verbatim, got '" & Result & "'");
   end Test_Compose_Identity_Out_Of_Range_Token_Verbatim;

   procedure Test_Compose_Identity_Malformed_Tokens_Verbatim (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      package Case_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, Aclida.UTF_8.UTF_8_String);
      Cases : constant Case_Vectors.Vector := ["{", "}", "{}", "{a}", "{123}", "{0", "x{"];
   begin
      for I in 1 .. Cases.Last_Index loop
         declare
            Result : constant Aclida.UTF_8.UTF_8_String :=
              Compose_Str (Ctx_Request (To_Latin_1 (Cases (I)), "x", "", 1));
         begin
            Assert
              (Result = Cases (I),
               "malformed token '" & To_Latin_1 (Cases (I)) & "' must be verbatim, got '" & To_Latin_1 (Result) & "'");
         end;
      end loop;
   end Test_Compose_Identity_Malformed_Tokens_Verbatim;

   procedure Test_Compose_Identity_Plural_Selection (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
   begin
      declare
         Result : constant String := To_Latin_1 (Compose_Str (Plural_Request ("{0} file", "{0} files", 1, "1")));
      begin
         Assert (Result = "1 file", "N = 1 selects the singular msgid, got '" & Result & "'");
      end;
      declare
         Result : constant String := To_Latin_1 (Compose_Str (Plural_Request ("{0} file", "{0} files", 2, "2")));
      begin
         Assert (Result = "2 files", "N = 2 selects the plural msgid, got '" & Result & "'");
      end;
      declare
         Result : constant String := To_Latin_1 (Compose_Str (Plural_Request ("{0} file", "{0} files", 0, "0")));
      begin
         Assert (Result = "0 files", "N = 0 selects the plural msgid, got '" & Result & "'");
      end;
   end Test_Compose_Identity_Plural_Selection;

   procedure Test_Compose_Identity_Non_ASCII_Params (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      --  «{0}» with the parameter é—✓, built from code points so the source
      --  encoding never matters and every anystrings backend sees the same
      --  code-point sequence.
      --  The UTF-8 octets of « (U+00AB), é (U+00E9), — (U+2014), ✓ (U+2713) and » (U+00BB).
      Open_Quote  : constant String := Character'Val (16#C2#) & Character'Val (16#AB#);
      Close_Quote : constant String := Character'Val (16#C2#) & Character'Val (16#BB#);
      Param       : constant String :=
        Character'Val (16#C3#)
        & Character'Val (16#A9#)
        & Character'Val (16#E2#)
        & Character'Val (16#80#)
        & Character'Val (16#94#)
        & Character'Val (16#E2#)
        & Character'Val (16#9C#)
        & Character'Val (16#93#);
      Template    : constant String := Open_Quote & "{0}" & Close_Quote;
      Expected    : constant String := Open_Quote & Param & Close_Quote;
      Req         : I18n.Translation_Request :=
        I18n.Make_Request (Kind => I18n.Message_Contextual, Msgid_Text => Template, Msgctxt_Text => "annotation");
   begin
      I18n.Add_Param (Req, Param);
      Assert (I18n.Compose_Identity (Req) = Expected, "non-ASCII parameters must survive the token scan");
   end Test_Compose_Identity_Non_ASCII_Params;

   procedure Test_Compose_Identity_Is_Opt_In (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app", Description => "Opt-in");
      Opt : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => "port", Description => "Port", Default_Hint => "8080");
   begin
      Root.Add_Option (App, Opt);
      Root.Set_Translation_Function (App, Raw_Msgid'Access);
      declare
         Out_Text : constant String := Root.Generate_Help (App, Width => 80);
      begin
         Assert
           (Has (Out_Text, "[default: {0}]"), "a callback that does not call Compose_Identity sees the raw template");
      end;
      Root.Set_Translation_Function (App, Composing'Access);
      declare
         Out_Text : constant String := Root.Generate_Help (App, Width => 80);
      begin
         Assert (Has (Out_Text, "[default: 8080]"), "a callback delegating to Compose_Identity sees the substitution");
      end;
   end Test_Compose_Identity_Is_Opt_In;

   ---------------------------------------------------------------------------
   --  Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Compose_Identity_No_Params", Test_Compose_Identity_No_Params'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Compose_Identity_Substitutes_In_Order", Test_Compose_Identity_Substitutes_In_Order'Access));
      S.Add_Test (Caller.Create ("Test_Compose_Identity_Repeated_Token", Test_Compose_Identity_Repeated_Token'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Compose_Identity_Out_Of_Range_Token_Verbatim",
            Test_Compose_Identity_Out_Of_Range_Token_Verbatim'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Compose_Identity_Malformed_Tokens_Verbatim", Test_Compose_Identity_Malformed_Tokens_Verbatim'Access));
      S.Add_Test
        (Caller.Create ("Test_Compose_Identity_Plural_Selection", Test_Compose_Identity_Plural_Selection'Access));
      S.Add_Test
        (Caller.Create ("Test_Compose_Identity_Non_ASCII_Params", Test_Compose_Identity_Non_ASCII_Params'Access));
      S.Add_Test (Caller.Create ("Test_Compose_Identity_Is_Opt_In", Test_Compose_Identity_Is_Opt_In'Access));
      return S;
   end Suite;

end Aclida_Compose_Identity_Tests;
