-------------------------------------------------------------------------------
--  Aclida_Compose_Identity_Tests - Compose_Identity helper (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Strings.Fixed;
with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.I18n;
with Aclida.CLI.Types.Constrained.Strings;

package body Aclida_Compose_Identity_Tests is

   package Arg renames Aclida.CLI.Arguments;
   package I18n renames Aclida.CLI.I18n;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Compose_Identity_Test);

   function "+" (S : String) return String_Type renames To_String_Type;

   function Has (S : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (S, Pattern) > 0);

   --  A contextual request with up to two ordered parameters.
   function Ctx_Request
     (Msgid : String; P1 : String := ""; P2 : String := ""; Count : Natural := 0) return I18n.Translation_Request
   is ((Kind         => I18n.Message_Contextual,
        Msgid        => +Msgid,
        Msgctxt      => +"annotation",
        Msgid_Plural => Empty_String,
        N            => 0,
        Params       => [1 => +P1, 2 => +P2, others => Empty_String],
        Param_Count  => Count));

   --  A plural request with one ordered parameter.
   function Plural_Request
     (Msgid : String; Msgid_Plural : String; N : Natural; P : String) return I18n.Translation_Request
   is ((Kind         => I18n.Message_Plural,
        Msgid        => +Msgid,
        Msgctxt      => Empty_String,
        Msgid_Plural => +Msgid_Plural,
        N            => N,
        Params       => [1 => +P, others => Empty_String],
        Param_Count  => 1));

   --  Identity callback: returns the msgid against which the family is
   --  checked.
   function Raw_Msgid (Request : I18n.Translation_Request) return String_Type
   is (Request.Msgid);

   --  Delegating callback: the opt-in path.
   function Composing (Request : I18n.Translation_Request) return String_Type
   is (I18n.Compose_Identity (Request));

   function WW (Code : Natural) return Wide_Wide_Character
   is (Wide_Wide_Character'Val (Code));

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   procedure Test_Compose_Identity_No_Params (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (I18n.Compose_Identity (Ctx_Request ("Options:")));
   begin
      Assert (Result = "Options:", "a no-parameter template is returned unchanged, got '" & Result & "'");
   end Test_Compose_Identity_No_Params;

   procedure Test_Compose_Identity_Substitutes_In_Order (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String :=
        To_Latin_1 (I18n.Compose_Identity (Ctx_Request ("[env: {0}{1}]", "NAME", ", sensitive", 2)));
   begin
      Assert (Result = "[env: NAME, sensitive]", "the two tokens substitute in order, got '" & Result & "'");
   end Test_Compose_Identity_Substitutes_In_Order;

   procedure Test_Compose_Identity_Repeated_Token (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (I18n.Compose_Identity (Ctx_Request ("{0}-{0}", "x", "", 1)));
   begin
      Assert (Result = "x-x", "a repeated token substitutes every occurrence, got '" & Result & "'");
   end Test_Compose_Identity_Repeated_Token;

   procedure Test_Compose_Identity_Out_Of_Range_Token_Verbatim (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Result : constant String := To_Latin_1 (I18n.Compose_Identity (Ctx_Request ("{9} {1}", "x", "", 1)));
   begin
      Assert (Result = "{9} {1}", "out-of-range tokens are copied verbatim, got '" & Result & "'");
   end Test_Compose_Identity_Out_Of_Range_Token_Verbatim;

   procedure Test_Compose_Identity_Malformed_Tokens_Verbatim (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.7
      pragma Unreferenced (T);
      Cases : constant array (1 .. 7) of String_Type := [+"{", +"}", +"{}", +"{a}", +"{123}", +"{0", +"x{"];
   begin
      for I in Cases'Range loop
         declare
            Result : constant String_Type := I18n.Compose_Identity (Ctx_Request (To_Latin_1 (Cases (I)), "x", "", 1));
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
         Result : constant String :=
           To_Latin_1 (I18n.Compose_Identity (Plural_Request ("{0} file", "{0} files", 1, "1")));
      begin
         Assert (Result = "1 file", "N = 1 selects the singular msgid, got '" & Result & "'");
      end;
      declare
         Result : constant String :=
           To_Latin_1 (I18n.Compose_Identity (Plural_Request ("{0} file", "{0} files", 2, "2")));
      begin
         Assert (Result = "2 files", "N = 2 selects the plural msgid, got '" & Result & "'");
      end;
      declare
         Result : constant String :=
           To_Latin_1 (I18n.Compose_Identity (Plural_Request ("{0} file", "{0} files", 0, "0")));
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
      Template : constant Wide_Wide_String := [WW (171), WW (123), WW (48), WW (125), WW (187)];
      Param    : constant Wide_Wide_String := [WW (233), WW (8212), WW (10003)];
      Expected : constant Wide_Wide_String := [WW (171), WW (233), WW (8212), WW (10003), WW (187)];
      Req      : constant I18n.Translation_Request :=
        (Kind         => I18n.Message_Contextual,
         Msgid        => From_Wide_Wide_String (Template),
         Msgctxt      => +"annotation",
         Msgid_Plural => Empty_String,
         N            => 0,
         Params       => [1 => From_Wide_Wide_String (Param), others => Empty_String],
         Param_Count  => 1);
   begin
      Assert
        (To_Wide_Wide_String (I18n.Compose_Identity (Req)) = Expected,
         "non-ASCII parameters must survive the token scan");
   end Test_Compose_Identity_Non_ASCII_Params;

   procedure Test_Compose_Identity_Is_Opt_In (T : in out Compose_Identity_Test) is
      --@covers llr_16_i18n.4
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := Root.New_Root_Command (Name => +"app", Description => +"Opt-in");
      Opt : constant Arg.Argument_Access :=
        String_Args.Create_Option (Long_Name => +"port", Description => +"Port", Default_Hint => "8080");
   begin
      Root.Add_Option (App, Opt);
      Root.Set_Translation_Function (App, Raw_Msgid'Access);
      declare
         Out_Text : constant String := To_Latin_1 (Root.Generate_Help (App, Width => 80));
      begin
         Assert
           (Has (Out_Text, "[default: {0}]"), "a callback that does not call Compose_Identity sees the raw template");
      end;
      Root.Set_Translation_Function (App, Composing'Access);
      declare
         Out_Text : constant String := To_Latin_1 (Root.Generate_Help (App, Width => 80));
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
