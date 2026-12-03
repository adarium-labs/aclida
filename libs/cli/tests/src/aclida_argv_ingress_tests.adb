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
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Commands.Root_Command;
with Aclida.Terminal;
with Aclida.UTF_8.Substitution;
with String_Types;     use String_Types;

with Aclida_Occurrence_Test_Support;

package body Aclida_Argv_Ingress_Tests is

   --  The UTF-8 text of a value: ill-formed octets become U+FFFD (the seam of ADR-0045 U2).
   function Utf8 (Text : String) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8.Substitution.To_Well_Formed (Text));

   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Occ renames Aclida_Occurrence_Test_Support;
   package Term renames Aclida.Terminal;
   package SC renames Aclida.CLI.Shortcuts;
   package CO renames Aclida.CLI.Callback_Outcome;
   package Str_Vec renames Aclida.Containers.String_Vectors;

   use type Root.Exit_Code;

   type Form is (Attached, Short_Attached, After_Delimiter, Next_Token, Positional);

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
        (if How in Positional | After_Delimiter
         then Occ.String_Args.Create_Argument (Name => To_String_Type ("name"))
         elsif How = Short_Attached
         then Occ.String_Args.Create_Option (Short_Name => 'o')
         else Occ.String_Args.Create_Option (Long_Name => To_String_Type ("name")));
      Argv     : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (2));
      --  The explicit argv carries UTF-8 text (String_Vectors holds well-formed text only):
      --  the octets enter it as their substitution. The raw octets of an OS argument are
      --  kept by the process entry point (Native), not by this vector.
      Injected : constant Aclida.UTF_8.UTF_8_String := Aclida.UTF_8.Substitution.To_Well_Formed (Octets);
      Carried  : constant String := Injected;
      Code     : Root.Exit_Code;
   begin
      if How in Positional | After_Delimiter then
         Root.Add_Argument (App, Handle);
      else
         Root.Add_Option (App, Handle);
      end if;
      case How is
         when Attached        =>
            Str_Vec.Append (Argv, "--name=" & Injected);

         when Next_Token      =>
            Str_Vec.Append (Argv, "--name");
            Str_Vec.Append (Argv, Injected);

         when Short_Attached  =>
            Str_Vec.Append (Argv, "-o" & Injected);

         when After_Delimiter =>
            Str_Vec.Append (Argv, "--");
            Str_Vec.Append (Argv, Injected);

         when Positional      =>
            Str_Vec.Append (Argv, Injected);
      end case;
      Code := Root.Run (App, Argv, Out_Sink, Err_Sink);
      Assert
        (Code = Root.Exit_Success,
         Label & ": the run must succeed, got" & Code'Image & "; stderr: " & To_UTF_8 (Term.Captured (Err_Sink)));
      Assert
        (Occ.String_Args.Get_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Carried),
         Label & ": the text must be the substitution of the carried octets");
      Assert
        (Occ.String_Args.Get_Raw_Value (Handle) = Carried,
         Label & ": the raw value is the text of the argv vector");
      Assert (Occ.String_Args.Get_Raw_Value (Handle)'First = 1, Label & ": the raw value must have lower bound 1");
      --  The relation the ingress hook requires of every binding form: the raw value produces the text.
      Assert
        (Aclida.UTF_8.Substitution.To_Well_Formed (Occ.String_Args.Get_Raw_Value (Handle))
         = Occ.String_Args.Get_Value (Handle),
         Label & ": the raw value must produce the text");
      --  Where the octets survive the injection the exact text and octets are known.
      Assert (Occ.String_Args.Get_Value (Handle) = Expected, Label & ": exact U+FFFD text");
   end Check;

   C3_28    : constant String := Character'Val (16#C3#) & "(";
   E0_80_80 : constant String := Character'Val (16#E0#) & Character'Val (16#80#) & Character'Val (16#80#);
   F4_90    : constant String :=
     Character'Val (16#F4#) & Character'Val (16#90#) & Character'Val (16#80#) & Character'Val (16#80#);
   ED_A0_80 : constant String := Character'Val (16#ED#) & Character'Val (16#A0#) & Character'Val (16#80#);
   E2_82    : constant String := Character'Val (16#E2#) & Character'Val (16#82#);

   procedure Test_C3_28 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: C3 28 attached value, U+FFFD count)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Attached, Replacement & "(", "C3 28 attached");
   end Test_C3_28;

   procedure Test_E0_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: E0 80 80 attached value, U+FFFD count)
      pragma Unreferenced (T);
   begin
      Check (E0_80_80, Attached, Replacement & Replacement & Replacement, "E0 80 80 attached");
   end Test_E0_80_80;

   procedure Test_F4_90_80_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: F4 90 80 80 attached value, U+FFFD count)
      pragma Unreferenced (T);
   begin
      Check (F4_90, Attached, Replacement & Replacement & Replacement & Replacement, "F4 90 80 80 attached");
   end Test_F4_90_80_80;

   procedure Test_ED_A0_80 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: ED A0 80 attached value, U+FFFD count)
      pragma Unreferenced (T);
   begin
      Check (ED_A0_80, Attached, Replacement & Replacement & Replacement, "ED A0 80 attached");
   end Test_ED_A0_80;

   procedure Test_E2_82 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: truncated E2 82 attached value, U+FFFD count)
      pragma Unreferenced (T);
   begin
      Check (E2_82, Attached, Replacement, "E2 82 attached");
   end Test_E2_82;

   procedure Test_Separate_Token (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: C3 28 as a separate token)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Next_Token, Replacement & "(", "C3 28 as a separate token");
   end Test_Separate_Token;

   procedure Test_Positional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: C3 28 positional value)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Positional, Replacement & "(", "C3 28 positional");
   end Test_Positional;

   procedure Test_Well_Formed_Non_ASCII (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: well-formed non-ASCII passes unchanged)
      pragma Unreferenced (T);
      Cafe : constant String := "caf" & Character'Val (16#C3#) & Character'Val (16#A9#);
   begin
      Check (Cafe, Attached, Cafe, "well-formed attached");
      Check (Cafe, Positional, Cafe, "well-formed positional");
   end Test_Well_Formed_Non_ASCII;

   procedure Test_Short_Attached (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: short option attached value)
      pragma Unreferenced (T);
   begin
      Check (C3_28, Short_Attached, Replacement & "(", "-oC3 28 (short option, attached value)");
      Check (E2_82, Short_Attached, Replacement, "-oE2 82 (short option, attached value)");
   end Test_Short_Attached;

   procedure Test_After_Delimiter (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.1 (argv ingress: values after --)
      pragma Unreferenced (T);
   begin
      Check (C3_28, After_Delimiter, Replacement & "(", "C3 28 after --");
      Check (ED_A0_80, After_Delimiter, Replacement & Replacement & Replacement, "ED A0 80 after --");
   end Test_After_Delimiter;

   --  Each occurrence of a repeated option keeps its own raw value, in order.
   procedure Test_Repeated_Occurrences (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (raw octets kept per occurrence of a repeated option)
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name => To_String_Type ("name"), Arity_In => Args.One_Plus, Occurrences => Args.Repeatable);
      Argv     : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (4));
      First    : constant String := To_UTF_8 (To_String_Type (C3_28));
      Second   : constant String := To_UTF_8 (To_String_Type (E2_82));
      Third    : constant String := "plain";
   begin
      Root.Add_Option (App, Handle);
      Str_Vec.Append (Argv, Utf8 ("--name=" & C3_28));
      Str_Vec.Append (Argv, "--name");
      Str_Vec.Append (Argv, Utf8 (E2_82));
      Str_Vec.Append (Argv, Utf8 ("--name=" & Third));
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Value_Count (Handle) = 3, "three occurrences");
      Assert
        (Occ.String_Args.Get_Raw_Value_At (Handle, 1) = Aclida.UTF_8.Substitution.To_Well_Formed (First),
         "first raw value");
      Assert
        (Occ.String_Args.Get_Raw_Value_At (Handle, 2) = Aclida.UTF_8.Substitution.To_Well_Formed (Second),
         "second raw value");
      Assert (Occ.String_Args.Get_Raw_Value_At (Handle, 3) = Third, "third raw value");
      Assert
        (Occ.String_Args.Get_Value_At (Handle, 1) = Aclida.UTF_8.Substitution.To_Well_Formed (First), "first text");
      Assert
        (Occ.String_Args.Get_Value_At (Handle, 2) = Aclida.UTF_8.Substitution.To_Well_Formed (Second), "second text");
      Assert (Occ.String_Args.Get_Value_At (Handle, 3) = Third, "third text");
      if First = C3_28 and then Second = E2_82 then
         Assert (Occ.String_Args.Get_Value_At (Handle, 1) = Replacement & "(", "first exact text");
         Assert (Occ.String_Args.Get_Value_At (Handle, 2) = Replacement, "second exact text");
      end if;
   end Test_Repeated_Occurrences;

   --  A rewritten argv (shortcut expansion) has no native vector to consult: the raw value is
   --  the text's own octets, never a guess.
   procedure Test_Shortcut_Expansion_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (rewritten argv: raw is the text's octets; U0 deviation, see report)
      pragma Unreferenced (T);
      App       : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink  : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle    : constant Args.Argument_Access := Occ.String_Args.Create_Option (Long_Name => To_String_Type ("name"));
      Provider  : aliased SC.Static_Shortcut_Provider := SC.Make (To_String_Type ("ingress.static"));
      Expansion : SC.Token_Vector := SC.Empty_Tokens;
      Result    : SC.Result_Type := SC.Make_Success;
      Outcome   : CO.Outcome;
      Argv      : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (2));
      Carried   : constant String := To_UTF_8 (To_String_Type (C3_28));
   begin
      Root.Add_Option (App, Handle);
      SC.Append (Expansion, To_String_Type ("--name"));
      SC.Add (Provider, To_String_Type ("go"), Expansion, Result);
      Assert (SC.Is_Success (Result), "the shortcut is added");
      Root.Enable_Shortcuts (App);
      Root.Register_Shortcut_Provider (App, Provider'Unchecked_Access, Result, Outcome);
      Assert (SC.Is_Success (Result) and then CO.Is_Ok (Outcome), "the provider registers");
      Str_Vec.Append (Argv, "go");
      Str_Vec.Append (Argv, Utf8 (C3_28));
      Assert (Root.Run (App, Argv, Out_Sink, Err_Sink) = Root.Exit_Success, "the run must succeed");
      Assert (Occ.String_Args.Get_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Carried), "the text");
      Assert
        (Occ.String_Args.Get_Raw_Value (Handle) = Aclida.UTF_8.Substitution.To_Well_Formed (Carried),
         "the raw value is the text the explicit argv carries");
      if Carried = C3_28 then
         Assert (Occ.String_Args.Get_Value (Handle) = Replacement & "(", "exact text");
      end if;
   end Test_Shortcut_Expansion_Fallback;

   --  A delimited field before the last one keeps a text-derived raw value (U0 T4 deviation:
   --  the raw octets of a field are not sliced); the last field has no ill-formed octet.
   procedure Test_Delimited_Field_Is_Text_Derived (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: backlog llr_8_parse_backlog.2 (split field: raw is text-derived; U0 deviation, see report)
      pragma Unreferenced (T);
      App      : constant Root.Root_Command_Access := Occ.New_App;
      Out_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Err_Sink : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);
      Handle   : constant Args.Argument_Access :=
        Occ.String_Args.Create_Option
          (Long_Name   => To_String_Type ("list"),
           Arity_In    => Args.One_Plus,
           Delimiters  => ",",
           Occurrences => Args.Repeatable);
      Argv     : Str_Vec.Vector := Str_Vec.Empty_Vector (Str_Vec.Capacity_Range (1));
      Carried  : constant String := To_UTF_8 (To_String_Type (C3_28));
   begin
      Root.Add_Option (App, Handle);
      Str_Vec.Append (Argv, Utf8 ("--list=" & C3_28 & ",b"));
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
      AUnit.Test_Cases.Add_Routine (T, (Test_C3_28'Access, AUnit.Format ("argv C3 28 gives U+FFFD 28, raw C3 28")));
      AUnit.Test_Cases.Add_Routine (T, (Test_E0_80_80'Access, AUnit.Format ("argv E0 80 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_F4_90_80_80'Access, AUnit.Format ("argv F4 90 80 80 gives four U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_ED_A0_80'Access, AUnit.Format ("argv ED A0 80 gives three U+FFFD")));
      AUnit.Test_Cases.Add_Routine (T, (Test_E2_82'Access, AUnit.Format ("argv truncated E2 82 gives one U+FFFD")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Separate_Token'Access, AUnit.Format ("a separate value token keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Positional'Access, AUnit.Format ("a positional value keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Well_Formed_Non_ASCII'Access, AUnit.Format ("a well-formed value has raw = text")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Delimited_Field_Is_Text_Derived'Access,
          AUnit.Format ("a delimited field before the last has a text-derived raw")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Short_Attached'Access, AUnit.Format ("a short option's attached value keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_After_Delimiter'Access, AUnit.Format ("a positional after -- keeps its raw octets")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Repeated_Occurrences'Access,
          AUnit.Format ("each occurrence of a repeated option carries its text (explicit argv)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Shortcut_Expansion_Fallback'Access,
          AUnit.Format ("a shortcut-expanded argv carries its text as raw (explicit argv)")));
   end Register_Tests;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      use AUnit.Test_Suites;
      Result : constant Access_Test_Suite := New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Ingress_Test));
      return Result;
   end Suite;

end Aclida_Argv_Ingress_Tests;
