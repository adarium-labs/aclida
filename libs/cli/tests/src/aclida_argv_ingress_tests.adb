-------------------------------------------------------------------------------
--  Aclida_Argv_Ingress_Tests - argv ingress keeps the native octets (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Cases;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.Terminal;
with Aclida.UTF_8.Substitution;
with String_Types; use String_Types;

with Aclida_Occurrence_Test_Support;

package body Aclida_Argv_Ingress_Tests is

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Term renames Aclida.Terminal;
   package Str_Vec renames Aclida.Containers.String_Vectors;

   use type Root.Exit_Code;

   type Form is (Attached, Next_Token, Positional);

   Replacement : constant String := Character'Val (16#EF#) & Character'Val (16#BF#) & Character'Val (16#BD#);

   --  A string option, or a positional argument, and the injected run that binds Octets to it.
   --  Expected is the text the substitution of Octets must give when the injected String_Type
   --  carries Octets unchanged (the standard backend); a backend that decodes them differently
   --  is checked against To_Well_Formed of what it carries (T3 convention).
   procedure Check (Octets : String; How : Form; Expected : String; Label : String) is
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        (if How = Positional
         then Occ.String_Args.Create_Argument (Name => To_String_Type ("name"))
         else Occ.String_Args.Create_Option (Long_Name => To_String_Type ("name")));
      Argv     : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (2));
      Injected : constant String_Type := To_String_Type (Octets);
      Carried  : constant String := To_UTF_8 (Injected);
      Code     : Root.Exit_Code;
   begin
      if How = Positional then
         Root.Add_Argument (App, Handle);
      else
         Root.Add_Option (App, Handle);
      end if;
      case How is
         when Attached   =>
            Str_Vec.Append (Argv, To_String_Type ("--name=" & Octets));

         when Next_Token   =>
            Str_Vec.Append (Argv, To_String_Type ("--name"));
            Str_Vec.Append (Argv, Injected);

         when Positional =>
            Str_Vec.Append (Argv, Injected);
      end case;
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert (Code = Root.Exit_Success, Label & ": the run must succeed, got" & Code'Image);
      Assert
        (Occ.String_Args.Get_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Carried),
         Label & ": the text must be the substitution of the carried octets");
      Assert (Occ.String_Args.Get_Raw_Value (Handle) = Carried, Label & ": the raw value must be the carried octets");
      Assert (Occ.String_Args.Get_Raw_Value (Handle)'First = 1, Label & ": the raw value must have lower bound 1");
      --  Where the octets survive the injection the exact text and octets are known.
      if Carried = Octets then
         Assert (Occ.String_Args.Get_Value (Handle) = Expected, Label & ": exact U+FFFD text");
         Assert (Occ.String_Args.Get_Raw_Value (Handle) = Octets, Label & ": exact raw octets");
      end if;
   end Check;

   C3_28    : constant String := Character'Val (16#C3#) & "(";
   E0_80_80 : constant String := Character'Val (16#E0#) & Character'Val (16#80#) & Character'Val (16#80#);
   F4_90    : constant String :=
     Character'Val (16#F4#) & Character'Val (16#90#) & Character'Val (16#80#) & Character'Val (16#80#);
   ED_A0_80 : constant String := Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#);
   E2_82    : constant String := Character'Val (16#E2#) & Character'Val (16#82#);

   procedure Test_C3_28 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Attached, Replacement & "(", "C3 28 attached");
   end Test_C3_28;

   procedure Test_E0_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (E0_80_80, Attached, Replacement & Replacement & Replacement, "E0 80 80 attached");
   end Test_E0_80_80;

   procedure Test_F4_90_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (F4_90, Attached, Replacement & Replacement & Replacement & Replacement, "F4 90 80 80 attached");
   end Test_F4_90_80_80;

   procedure Test_ED_A0_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (ED_A0_80, Attached, Replacement & Replacement & Replacement, "ED A0 80 attached");
   end Test_ED_A0_80;

   procedure Test_E2_82 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (E2_82, Attached, Replacement, "E2 82 attached");
   end Test_E2_82;

   procedure Test_Separate_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Next_Token, Replacement & "(", "C3 28 as a separate token");
   end Test_Separate_Token;

   procedure Test_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Positional, Replacement & "(", "C3 28 positional");
   end Test_Positional;

   procedure Test_Well_Formed_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
      Cafe : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   begin
      Check (Cafe, Attached, Cafe, "well-formed attached");
      Check (Cafe, Positional, Cafe, "well-formed positional");
   end Test_Well_Formed_Non_ASCII;

   --  A delimited field before the last one keeps a text-derived raw value (U0 T4 deviation:
   --  the raw octets of a field are not sliced); the last field has no ill-formed octet.
   procedure Test_Delimited_Field_Is_Text_Derived (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: U0 prototype; the UTF-8 LLR ids are pending (requirements-changes.md 4.5)
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name  => To_String_Type ("list"),
           Arity_In   => Args.One_Plus,
           Delimiters => ",",
           Occurrences => Args.Repeatable);
      Argv     : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (1));
      Carried  : constant String := To_UTF_8 (To_String_Type (C3_28));
   begin
      Root.Add_Option (App, Handle);
      Str_Vec.Append (Argv, To_String_Type ("--list=" & C3_28 & ",b"));
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 2, "two fields");
      Assert
        (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = Aclida.UTF_8.Substitution.To_Well_Formed (Carried),
         "a field before the last keeps the text as its raw value");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = "b", "the last field is exact");
   end Test_Delimited_Field_Is_Text_Derived;

   type Ingress_Test is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Ingress_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Ingress_Test);

   overriding
   function Name (T : Ingress_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Aclida_Argv_Ingress_Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Ingress_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_C3_28'Access,
          AUnit.Format ("argv C3 28 gives U+FFFD 28, raw C3 28")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_E0_80_80'Access,
          AUnit.Format ("argv E0 80 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_F4_90_80_80'Access,
          AUnit.Format ("argv F4 90 80 80 gives four U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_ED_A0_80'Access,
          AUnit.Format ("argv ED A0 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_E2_82'Access,
          AUnit.Format ("argv truncated E2 82 gives one U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Separate_Token'Access,
          AUnit.Format ("a separate value token keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Positional'Access,
          AUnit.Format ("a positional value keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Well_Formed_Non_ASCII'Access,
          AUnit.Format ("a well-formed value has raw = text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Delimited_Field_Is_Text_Derived'Access,
          AUnit.Format ("a delimited field before the last has a text-derived raw")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test));
      return Result;
   end Suite;

end Aclida_Argv_Ingress_Tests;
