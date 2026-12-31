-------------------------------------------------------------------------------
--  Aclida_Radix_Literal_Tests - Radix literals for integer and modular
--  values (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-016)

with Aclida.UTF_8;
with Ada.Containers.Indefinite_Holders;
with Ada.Strings.Fixed;
with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;

with Aclida.CLI.I18n;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Modular;
with Aclida.CLI.Value_Providers;

with Aclida_Occurrence_Test_Support; use Aclida_Occurrence_Test_Support;

with Aclida_Value_Support;

package body Aclida_Radix_Literal_Tests is

   package VP renames Aclida.CLI.Value_Providers;

   use type Root.Exit_Code;

   package UTF_8_Holders is new Ada.Containers.Indefinite_Holders (Aclida.UTF_8.UTF_8_String);

   type Checksum is mod 2**32;
   type Port is range 1 .. 65_535;
   type Word_64 is mod 2**64;

   package Checksum_Args is new Aclida.CLI.Types.Constrained.Modular (T => Checksum);
   package Port_Args is new Aclida.CLI.Types.Constrained.Integers (T => Port);
   package Word_64_Args is new Aclida.CLI.Types.Constrained.Modular (T => Word_64);

   ---------------------------------------------------------------------------
   --  Stub value provider (canned values for one option name)
   ---------------------------------------------------------------------------

   type One_Value_Provider is new VP.Value_Provider with record
      Match_Name : UTF_8_Holders.Holder := UTF_8_Holders.To_Holder ("");
      Values     : VP.Value_Vector := VP.Empty_Values;
   end record;

   overriding
   function Name (Self : One_Value_Provider) return Aclida.UTF_8.UTF_8_String;
   overriding
   function Lookup
     (Self : One_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result;

   overriding
   function Name (Self : One_Value_Provider) return Aclida.UTF_8.UTF_8_String is
      pragma Unreferenced (Self);
   begin
      return "radix-stub";
   end Name;

   overriding
   function Lookup
     (Self : One_Value_Provider; Long_Name : Aclida.UTF_8.UTF_8_String; Path : VP.Command_Path) return VP.Lookup_Result
   is
      pragma Unreferenced (Path);
   begin
      if Self.Match_Name.Element /= Long_Name then
         return VP.Make_Skipped;
      end if;
      return VP.Make_Found (Self.Values);
   end Lookup;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function New_Checksum return Args.Argument_Access
   is (Checksum_Args.Create_Option (Long_Name => "checksum", Description => "checksum"));

   function New_Port return Args.Argument_Access
   is (Port_Args.Create_Option (Long_Name => "port", Description => "port"));

   function Help_Has (Help : String; Pattern : String) return Boolean
   is (Ada.Strings.Fixed.Index (Help, Pattern) > 0);

   --  Run "--checksum <Image>" and check the bound value.
   procedure Assert_Checksum (Image : String; Expected : Checksum) is
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := New_Checksum;
   begin
      Root.Add_Option (App, Opt);
      Assert
        (Root.Run (App, Argv ("--checksum " & Image)) = Root.Exit_Success, "--checksum " & Image & " must be accepted");
      Assert
        (Checksum_Args.Get_Value (Opt) = Expected,
         "--checksum " & Image & " must bind" & Expected'Image & ", got" & Checksum_Args.Get_Value (Opt)'Image);
   end Assert_Checksum;

   procedure Assert_Rejected (Opt_Name : String; Image : String; Opt : Args.Argument_Access) is
      App : constant Root.Root_Command_Access := New_App;
   begin
      Reset_Spies;
      Root.Add_Option (App, Opt);
      Assert
        (Root.Run (App, Argv ("--" & Opt_Name & " " & Image)) = Root.Exit_Usage_Error,
         "--" & Opt_Name & " " & Image & " must be rejected");
      Assert (No_Handler_Ran, "--" & Opt_Name & " " & Image & ": no handler may run");
   end Assert_Rejected;

   ---------------------------------------------------------------------------
   --  Test case
   ---------------------------------------------------------------------------

   type Radix_Literal_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Radix_Literal_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (T : in out Radix_Literal_Test);
   overriding
   procedure Set_Up (T : in out Radix_Literal_Test);
   overriding
   procedure Tear_Down (T : in out Radix_Literal_Test);

   overriding
   function Name (T : Radix_Literal_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Radix literals for integer and modular values (FUNC-VAL-016, KI-014)");
   end Name;

   overriding
   procedure Set_Up (T : in out Radix_Literal_Test) is
      pragma Unreferenced (T);
   begin
      Reset_Spies;
      Clear_Env ("APP_CHECKSUM");
   end Set_Up;

   overriding
   procedure Tear_Down (T : in out Radix_Literal_Test) is
      pragma Unreferenced (T);
   begin
      Aclida.CLI.I18n.Deactivate;
      Reset_Spies;
      Clear_Env ("APP_CHECKSUM");
   end Tear_Down;

   ---------------------------------------------------------------------------
   --  Tests
   ---------------------------------------------------------------------------

   --  AC1-AC3: every literal form binds the right modular value.
   --  @relation(FUNC-VAL-016)
   procedure Test_AC1_AC3_Modular_Forms (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18 llr_9_val.20
      pragma Unreferenced (T);
   begin
      Assert_Checksum ("0xCAFEBABE", 3_405_691_582);
      Assert_Checksum ("0XcafeBABE", 3_405_691_582);
      Assert_Checksum ("0o17", 15);
      Assert_Checksum ("0b1111", 15);
      Assert_Checksum ("16#F#", 15);
      Assert_Checksum ("15", 15);
      Assert_Checksum ("16#F#E1", 240);
      Assert_Checksum ("0xFFFF_FFFF", Checksum'Last);
      Assert_Rejected ("checksum", "0x1_0000_0000", New_Checksum);
   end Test_AC1_AC3_Modular_Forms;

   --  AC4-AC6: out-of-range, negative modular and malformed literals.
   --  @relation(FUNC-VAL-016)
   procedure Test_AC4_AC6_Rejections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18 llr_9_val.20
      pragma Unreferenced (T);
   begin
      Assert_Rejected ("checksum", "-1", New_Checksum);
      Assert_Rejected ("checksum", "-0x1", New_Checksum);
      Assert_Rejected ("port", "-0x1", New_Port);
      Assert_Rejected ("port", "0x1_0000", New_Port);
      Assert_Rejected ("port", "1e3", New_Port);
      Assert_Rejected ("port", "8.0", New_Port);
      Assert_Rejected ("port", "0x", New_Port);
      Assert_Rejected ("port", "16#G#", New_Port);
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Port;
      begin
         Reset_Spies;
         Root.Add_Option (App, Opt);
         Assert (Root.Run (App, Argv ("--port 0x50")) = Root.Exit_Success, "AC5: --port 0x50 must be accepted");
         Assert (Port_Args.Get_Value (Opt) = 80, "AC5: --port 0x50 binds 80");
      end;
   end Test_AC4_AC6_Rejections;

   --  AC7: surrounding spaces are ignored (typed conversion, any source).
   --  @relation(FUNC-VAL-016)
   procedure Test_AC7_Surrounding_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      pragma Unreferenced (T);
      Opt : constant Args.Argument_Access := New_Port;
   begin
      Aclida_Value_Support.Add_Accepted (Opt.all, " 80 ");
      Assert (Port_Args.Get_Value (Opt) = 80, "AC7: ' 80 ' converts to 80");
   end Test_AC7_Surrounding_Spaces;

   --  AC8: environment and configuration-provider values.
   --  @relation(FUNC-VAL-016)
   procedure Test_AC8_Environment_And_Provider (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.19
      pragma Unreferenced (T);
   begin
      Set_Env ("APP_CHECKSUM", "0xCAFEBABE");
      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Checksum;
      begin
         Root.Set_Env_Prefix (App, ENV_PREFIX);
         Root.Add_Option (App, Opt);
         Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "AC8: APP_CHECKSUM=0xCAFEBABE must be accepted");
         Assert (Checksum_Args.Get_Value (Opt) = 3_405_691_582, "AC8: the environment value binds 3405691582");
      end;
      Clear_Env ("APP_CHECKSUM");

      declare
         App : constant Root.Root_Command_Access := New_App;
         Opt : constant Args.Argument_Access := New_Checksum;
         P   : aliased One_Value_Provider;
      begin
         P.Match_Name := UTF_8_Holders.To_Holder ("checksum");
         VP.Append (P.Values, "0xCAFEBABE");
         Root.Add_Option (App, Opt);
         Root.Register_Value_Provider (App, P'Unchecked_Access);
         Assert (Root.Run (App, Argv ("")) = Root.Exit_Success, "AC8: a provider value 0xCAFEBABE must be accepted");
         Assert (Checksum_Args.Get_Value (Opt) = 3_405_691_582, "AC8: the provider value binds 3405691582");
      end;
   end Test_AC8_Environment_And_Provider;

   --  AC9: the whole mod 2**64 range, beyond Long_Long_Integer'Last.
   --  @relation(FUNC-VAL-016)
   procedure Test_AC9_Full_Modular_64 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.18
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access := New_App;
      Opt : constant Args.Argument_Access := Word_64_Args.Create_Option (Long_Name => "mask", Description => "mask");
   begin
      Root.Add_Option (App, Opt);
      Assert
        (Root.Run (App, Argv ("--mask 0xFFFF_FFFF_FFFF_FFFF")) = Root.Exit_Success,
         "AC9: --mask 0xFFFF_FFFF_FFFF_FFFF must be accepted");
      Assert (Word_64_Args.Get_Value (Opt) = Word_64'Last, "AC9: binds Word_64'Last");
   end Test_AC9_Full_Modular_64;

   --  AC10: help keeps decimal ranges and defaults.
   --  @relation(FUNC-VAL-016)
   procedure Test_AC10_Help_Stays_Decimal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_9_val.21
      pragma Unreferenced (T);
      --  No translation spy: the spy echoes msgids ("[default: {0}]")
      App : constant Root.Root_Command_Access := Root.New_Root_Command (Name => "app");
      Opt : constant Args.Argument_Access :=
        Checksum_Args.Create_Option (Long_Name => "checksum", Description => "checksum", Default => 16#FF#);
   begin
      Root.Add_Option (App, Opt);
      declare
         Help : constant String := Root.Generate_Help (App, Width => 200);
      begin
         Assert (Help_Has (Help, "default: 255"), "AC10: the default is shown in decimal, help was:" & ASCII.LF & Help);
         Assert (not Help_Has (Help, "16#") and then not Help_Has (Help, "0x"), "AC10: no radix literal in help");
      end;
   end Test_AC10_Help_Stays_Decimal;

   ---------------------------------------------------------------------------
   --  Registration
   ---------------------------------------------------------------------------

   overriding
   procedure Register_Tests (T : in out Radix_Literal_Test) is
      use AUnit.Test_Cases;
   begin
      Add_Routine (T, (Test_AC1_AC3_Modular_Forms'Access, AUnit.Format ("016-AC1..3: modular literal forms")));
      Add_Routine (T, (Test_AC4_AC6_Rejections'Access, AUnit.Format ("016-AC4..6: range and malformed literals")));
      Add_Routine (T, (Test_AC7_Surrounding_Spaces'Access, AUnit.Format ("016-AC7: surrounding spaces ignored")));
      Add_Routine
        (T, (Test_AC8_Environment_And_Provider'Access, AUnit.Format ("016-AC8: environment and provider values")));
      Add_Routine (T, (Test_AC9_Full_Modular_64'Access, AUnit.Format ("016-AC9: full mod 2**64 range")));
      Add_Routine (T, (Test_AC10_Help_Stays_Decimal'Access, AUnit.Format ("016-AC10: help stays decimal")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Radix_Literal_Test));
      return Result;
   end Suite;

end Aclida_Radix_Literal_Tests;
